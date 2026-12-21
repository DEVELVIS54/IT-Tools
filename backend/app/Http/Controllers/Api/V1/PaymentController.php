<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\OrderStatus;
use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Services\Payment\PaymentService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentController extends Controller
{
    public function __construct(private readonly PaymentService $payments) {}

    /** Démarre le paiement d'une commande : renvoie le lien FedaPay. */
    public function pay(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->user_id === $request->user()->id, 403, 'Cette commande ne vous appartient pas.');

        if ($order->status !== OrderStatus::EnAttente) {
            return ApiResponse::error('Cette commande ne peut plus être payée.', null, 422);
        }

        $payment = $this->payments->initiate($order);

        return ApiResponse::success([
            'transaction_id' => $payment->fedapay_transaction_id,
            'payment_url' => $this->payments->paymentUrl($payment),
        ], 'Paiement initialisé.');
    }

    /** Après retour du prestataire : vérifie et met à jour le statut. */
    public function status(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->user_id === $request->user()->id, 403, 'Cette commande ne vous appartient pas.');

        if ($order->payment) {
            $this->payments->refresh($order->payment);
            $order->refresh()->load('payment');
        }

        return ApiResponse::success([
            'order_status' => $order->status->value,
            'payment_status' => $order->payment?->status->value,
        ]);
    }
}
