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
        $client = [
            'firstname' => $customer->first_name,
            'lastname' => $customer->last_name,
            'email' => $customer->email,
        ];

        // En sandbox, le seul opérateur est « Momo Test » et ses numéros de
        // succès sont béninois : on pré-remplit la page FedaPay avec ce numéro,
        // sinon elle choisit un autre pays et la transaction échoue.
        if (config('fedapay.environment') === 'sandbox' && config('fedapay.test_phone')) {
            $client['phone_number'] = [
                'number' => (string) config('fedapay.test_phone'),
                'country' => (string) config('fedapay.test_country'),
            ];
        }

        $transaction = Transaction::create([
            'description' => 'Commande '.$order->reference,
            'amount' => (int) $order->total,
            'currency' => ['iso' => config('fedapay.currency', 'XOF')],
            'callback_url' => rtrim((string) config('ittools.frontend_url'), '/').'/paiement/retour?order='.$order->id,
            'customer' => $client,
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

        // Sans secret, une signature calculée avec une clé vide serait acceptée :
        // n'importe qui pourrait alors fabriquer un faux « approved ».
        if ($secret === '') {
            Log::error('fedapay.webhook_secret_missing');

            return null;
        }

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

        // On ne croit pas le statut du message : on le redemande à FedaPay.
        // Une erreur réseau remonte en 500 et FedaPay renverra le webhook.
        $transactionId = (string) $entity->id;

        return ['transaction_id' => $transactionId, 'status' => $this->verify($transactionId)];
    }
}
