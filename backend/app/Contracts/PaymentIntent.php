<?php

namespace App\Contracts;

/** Résultat de l'initialisation d'un paiement : transaction + lien de paiement. */
final class PaymentIntent
{
    public function __construct(
        public readonly string $transactionId,
        public readonly string $paymentUrl,
        public readonly ?string $token = null,
    ) {}
}
