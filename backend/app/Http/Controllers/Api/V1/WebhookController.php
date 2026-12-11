<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Payment\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Webhook FedaPay (cahier des charges, section 7). Non authentifie mais signe.
 * Idempotent : un webhook recu deux fois ne valide la commande qu'une fois.
 */
class WebhookController extends Controller
{
    public function __construct(private readonly PaymentService $payments) {}

    public function fedapay(Request $request): JsonResponse
    {
        $event = $this->payments->parseWebhook($request);

        if ($event === null) {
            return response()->json(['message' => 'Signature invalide.'], 400);
        }

        $this->payments->applyStatus($event['transaction_id'], $event['status']);

        return response()->json(['received' => true]);
    }
}