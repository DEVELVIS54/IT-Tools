<?php

namespace App\Services\Payment;

use App\Contracts\PaymentGateway;

/** Choisit la passerelle de paiement selon la configuration (fedapay ou fake). */
final class PaymentGatewayFactory
{
    public static function make(): PaymentGateway
    {
        return config('fedapay.driver') === 'fedapay'
            ? new FedaPayGateway
            : new FakePaymentGateway;
    }
}