<?php

namespace App\Services\Payment;

use App\Contracts\PaymentGateway;
use App\Contracts\PaymentIntent;
use App\Models\Order;
use FedaPay\FedaPay;
use FedaPay\Transaction;
use FedaPay\Webhook;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use RuntimeException;

/**
 * Passerelle FedaPay réelle (sandbox). Activée dès qu'une clé secrète est
 * renseignée dans .env. Isolée ici : c'est la seule classe à toucher pour
 * changer de prestataire.
 */
class FedaPayGateway implements PaymentGateway
{
    public function __construct()
    {
        FedaPay::setApiKey((string) config('fedapay.secret_key'));
        FedaPay::setEnvironment((string) config('fedapay.environment', 'sandbox'));
    }

    public function createTransaction(Order $order): PaymentIntent
    {
        $customer = $order->user;
        $transaction = Transaction::create([
            'description' => 'Commande '.$order->reference,
            'amount' => (int) $order->total,
            'currency' => ['iso' => config('fedapay.currency', 'XOF')],
            'callback_url' => rtrim((string) config('ittools.frontend_url'), '/').'/paiement/retour?order='.$order->id,
            'customer' => [
                'firstname' => $customer->first_name,
                'lastname' => $customer->last_name,
                'email' => $customer->email,
            ],
        ]);

        $token = $transaction->generateToken();

        return new PaymentIntent((string) $transaction->id, (string) $token->url, (string) $token->token);
    }

    public function verify(string $transactionId): string
    {
        $transaction = Transaction::retrieve($transactionId);

        return (string) $transaction->status;
    }

    public function parseWebhook(Request $request): ?array
    {
        $secret = (string) config('fedapay.webhook_secret');
        $signature = $request->header('X-FEDAPAY-SIGNATURE', '');

        try {
            $event = Webhook::constructEvent($request->getContent(), $signature, $secret);
        } catch (\Throwable $e) {
            Log::warning('fedapay.webhook_invalid', ['message' => $e->getMessage()]);

            return null;
        }

        $entity = $event->entity ?? null;
        if (! $entity || ! isset($entity->id, $entity->status)) {
            throw new RuntimeException('Webhook FedaPay sans entité de transaction.');
        }

        return ['transaction_id' => (string) $entity->id, 'status' => (string) $entity->status];
    }
}
