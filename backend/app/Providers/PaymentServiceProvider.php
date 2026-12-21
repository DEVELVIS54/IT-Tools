<?php

namespace App\Providers;

use App\Contracts\PaymentGateway;
use App\Services\Payment\PaymentGatewayFactory;
use Illuminate\Support\ServiceProvider;

class PaymentServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Choix de la passerelle selon la configuration (fedapay ou fake)
        $this->app->bind(PaymentGateway::class, fn () => PaymentGatewayFactory::make());
    }

    public function boot(): void
    {
        //
    }
}
