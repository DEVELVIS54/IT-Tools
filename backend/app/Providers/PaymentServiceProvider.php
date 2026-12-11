<?php

namespace App\Providers;

use App\Contracts\PaymentGateway;
use App\Services\Payment\FakePaymentGateway;
use App\Services\Payment\FedaPayGateway;
use Illuminate\Support\ServiceProvider;

class PaymentServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Choix de la passerelle selon la configuration (fedapay ou fake)
        $this->app->bind(PaymentGateway::class, function () {
            return config('fedapay.driver') === 'fedapay'
                ? new FedaPayGateway
                : new FakePaymentGateway;
        });
    }

    public function boot(): void
    {
        //
    }
}
