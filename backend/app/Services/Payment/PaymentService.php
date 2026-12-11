<?php

namespace App\Services\Payment;

use App\Contracts\PaymentGateway;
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
 * traitement du webhook (idempotent), passage de la commande à « payée ».
 */
class PaymentService
{
    public function __construct(private readonly PaymentGateway $gateway) {}

    /**
     * Initialise (ou réutilise) la transaction de paiement d'une commande.
     * Une seule transaction FedaPay par commande (cahier des charges, section 15.3).
     */
    public function initiate(Order $order): Payment
    {
        $payment = $order->payment;

        // Transaction déjà créée et non échouée : on la réutilise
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
     * Applique un statut reçu du prestataire (webhook ou vérification).
     * Idempotent : une transaction déjà validée ne l'est pas deux fois.
     */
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
                return; // déjà traité
            }

            $order = $payment->order()->lockForUpdate()->first();

            if ($status === PaymentStatus::Approved) {
                $payment->update(['status' => PaymentStatus::Approved, 'paid_at' => now()]);
                // Passage en « payée » seulement depuis « en attente »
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
