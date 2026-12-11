<?php

namespace App\Providers;

use Illuminate\Support\ServiceProvider;
use Intervention\Image\Drivers\Gd\Driver;
use Intervention\Image\ImageManager;

class CatalogServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Pilote GD (installé dans l'image Docker) pour Intervention Image v3
        $this->app->singleton(ImageManager::class, fn () => new ImageManager(new Driver));
    }

    public function boot(): void
    {
        //
    }
}
