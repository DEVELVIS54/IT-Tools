<?php

namespace App\Services\Payment;

use App\Contracts\PaymentGateway;
use App\Contracts\PaymentIntent;
use App\Models\Order;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

/**
 * Passerelle simulée pour le développement local sans clés FedaPay.
 * Le lien de paiement pointe vers une page interne qui simule accepté/refusé.
 */
class FakePaymentGateway implements PaymentGateway
{
    public function createTransaction(Order $order): PaymentIntent
    {
        $txId = 'FAKE-'.Str::upper(Str::random(12));
        $url = rtrim((string) config('ittools.frontend_url'), '/')
            ."/paiement/simulation?order={$order->id}&tx={$txId}";

        return new PaymentIntent($txId, $url, 'fake-token');
    }

    public function verify(string $transactionId): string
    {
        return 'approved';
    }

    /** En simulation, le webhook n'est pas signé : on fait confiance au corps JSON. */
    public function parseWebhook(Request $request): ?array
    {
        $txId = $request->input('transaction_id');
        $status = $request->input('status', 'approved');
        if (! $txId) {
            return null;
        }

        return ['transaction_id' => (string) $txId, 'status' => (string) $status];
    }
}
