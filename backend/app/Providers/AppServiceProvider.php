<?php

namespace App\Providers;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        // En local : erreur sur lazy loading (N+1), attributs inconnus, accès à des attributs absents
        Model::shouldBeStrict(! $this->app->isProduction());
    }
}
