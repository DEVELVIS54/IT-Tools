<?php

namespace App\Contracts;

use App\Models\Order;
use Illuminate\Http\Request;

/**
 * Interface de paiement : un fournisseur se remplace en changeant une seule
 * classe (cahier des charges, section 15.2).
 */
interface PaymentGateway
{
    /** Crée la transaction chez le prestataire et renvoie le lien de paiement. */
    public function createTransaction(Order $order): PaymentIntent;

    /** Interroge le prestataire pour connaître le statut d'une transaction. */
    public function verify(string $transactionId): string;

    /**
     * Valide et décode un webhook. Renvoie ['transaction_id' => ..., 'status' => ...]
     * ou null si la signature est invalide.
     */
    public function parseWebhook(Request $request): ?array;
}
