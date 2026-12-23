<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Symfony\Component\Mailer\Bridge\Brevo\Transport\BrevoTransportFactory;
use Symfony\Component\Mailer\Transport\Dsn;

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

        $this->configureRateLimiting();

        // Transport "brevo" : envoi des e-mails par l'API HTTP de Brevo
        Mail::extend('brevo', fn (array $config) => (new BrevoTransportFactory)->create(
            new Dsn('brevo+api', 'default', (string) $config['key'])
        ));
    }

    /** Limitation de débit (anti force brute), cahier des charges section 11. */
    private function configureRateLimiting(): void
    {
        RateLimiter::for('api', fn (Request $request) => Limit::perMinute(120)
            ->by($request->user()?->id ?: $request->ip()));

        RateLimiter::for('login', fn (Request $request) => Limit::perMinute(10)->by($request->ip()));

        // L'inscription révèle si un e-mail est déjà pris : on empêche de tester une liste
        RateLimiter::for('register', fn (Request $request) => [
            Limit::perMinute(5)->by('minute|'.$request->ip()),
            Limit::perHour(20)->by('heure|'.$request->ip()),
        ]);

        // Écritures anonymes : les bases gratuites (Neon, Atlas) ont un petit quota
        RateLimiter::for('cart', fn (Request $request) => Limit::perMinute(30)->by($request->ip()));
        RateLimiter::for('events', fn (Request $request) => [
            Limit::perMinute(40)->by('minute|'.$request->ip()),
            Limit::perDay(3000)->by('jour|'.$request->ip()),
        ]);

        // Limiteurs nommés : « throttle:10,1 » partagerait son compteur avec les autres
        // routes du même client (ex. /events), qui serait alors bloqué à tort.
        $parClient = fn (Request $request) => $request->user()?->id ?: $request->ip();
        RateLimiter::for('orders', fn (Request $request) => Limit::perMinute(10)->by($parClient($request)));
        RateLimiter::for('profile', fn (Request $request) => Limit::perMinute(10)->by($parClient($request)));
        RateLimiter::for('verification', fn (Request $request) => Limit::perMinute(6)->by($parClient($request)));

        RateLimiter::for('password', fn (Request $request) => [
            Limit::perMinute(5)->by($request->ip()),
            Limit::perHour(10)->by('pwd|'.mb_strtolower((string) $request->input('email'))),
        ]);
    }
}
