<?php

namespace App\Services\Payment;

use App\Contracts\PaymentGateway;
use Illuminate\Http\Request;
use App\Enums\OrderStatus;
use App\Enums\PaymentStatus;
use App\Models\Order;
use App\Models\Payment;
use App\Notifications\PaymentConfirmedNotification;
use App\Support\AdminLogger;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/**
 * Orchestration du paiement : initialisation (une transaction par commande),
 * traitement du webhook (idempotent), passage de la commande a "payee".
 */
class PaymentService
{
    /** Passerelle fournie par PaymentServiceProvider (fedapay ou fake selon .env). */
    public function __construct(private readonly PaymentGateway $gateway) {}

    /** Valide et decode un webhook via la passerelle. */
    public function parseWebhook(Request $request): ?array
    {
        return $this->gateway->parseWebhook($request);
    }

    public function initiate(Order $order): Payment
    {
        $payment = $order->payment;

        // Une tentative échouée chez FedaPay doit laisser place à une nouvelle transaction
        if ($payment) {
            $this->refresh($payment);
            $payment->refresh();
        }

        if ($payment && $payment->fedapay_transaction_id && $payment->status === PaymentStatus::Pending) {
            return $payment;
        }

        $intent = $this->gateway->createTransaction($order);

        $payment = Payment::updateOrCreate(
            ['order_id' => $order->id],
            [
                'provider' => config('fedapay.driver'),
                'fedapay_transaction_id' => $intent->transactionId,
                'amount' => $order->total,
                'currency' => config('fedapay.currency', 'XOF'),
                'status' => PaymentStatus::Pending,
                'payload' => ['payment_url' => $intent->paymentUrl],
            ],
        );

        return $payment;
    }

    public function paymentUrl(Payment $payment): ?string
    {
        return $payment->payload['payment_url'] ?? null;
    }

    /**
     * Interroge FedaPay quand le paiement est encore « pending » : au retour
     * du client, on n'attend pas le webhook (qui n'arrive jamais en local et
     * peut avoir du retard en ligne). Sans effet avec la passerelle simulée.
     */
    public function refresh(Payment $payment): void
    {
        if ($payment->provider !== 'fedapay'
            || $payment->status !== PaymentStatus::Pending
            || ! $payment->fedapay_transaction_id) {
            return;
        }

        try {
            $status = $this->gateway->verify($payment->fedapay_transaction_id);
        } catch (\Throwable $e) {
            Log::warning('payment.verify_failed', ['tx' => $payment->fedapay_transaction_id, 'message' => $e->getMessage()]);

            return;
        }

        $this->applyStatus($payment->fedapay_transaction_id, $status);
    }

    public function applyStatus(string $transactionId, string $providerStatus): void
    {
        $status = $this->mapStatus($providerStatus);

        DB::transaction(function () use ($transactionId, $status) {
            $payment = Payment::where('fedapay_transaction_id', $transactionId)->lockForUpdate()->first();
            if (! $payment) {
                Log::warning('payment.unknown_transaction', ['tx' => $transactionId]);

                return;
            }

            if ($payment->status === $status) {
                return;
            }

            $order = $payment->order()->lockForUpdate()->first();

            if ($status === PaymentStatus::Approved) {
                $payment->update(['status' => PaymentStatus::Approved, 'paid_at' => now()]);
                if ($order && $order->transitionTo(OrderStatus::Payee, ['paid_at' => now()])) {
                    Log::info('payment.approved', ['order' => $order->reference]);
                    AdminLogger::log(null, 'order.paid', $order, ['amount' => $order->total]);
                    $order->user->notify(new PaymentConfirmedNotification($order));
                }
            } else {
                $payment->update(['status' => $status]);
                Log::info('payment.not_approved', ['tx' => $transactionId, 'status' => $status->value]);
            }
        });
    }

    private function mapStatus(string $providerStatus): PaymentStatus
    {
        return match (mb_strtolower($providerStatus)) {
            'approved' => PaymentStatus::Approved,
            'declined' => PaymentStatus::Declined,
            'canceled', 'cancelled' => PaymentStatus::Canceled,
            'refunded' => PaymentStatus::Refunded,
            default => PaymentStatus::Pending,
        };
    }
}