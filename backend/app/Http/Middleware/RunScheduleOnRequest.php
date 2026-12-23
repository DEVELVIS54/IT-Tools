<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Cache;
use Symfony\Component\HttpFoundation\Response;

/**
 * Remplace le planificateur (schedule:work) la ou aucun processus de fond n'est
 * disponible (Render gratuit) : apres une requete, lance les taches periodiques
 * au plus une fois toutes les 5 minutes. Active par SCHEDULE_ON_REQUEST=true.
 *
 * Le service se met en veille sans visite : une commande impayee est donc
 * annulee a la premiere requete apres le delai, ce qui suffit puisque le stock
 * n'est consulte que pendant des requetes.
 */
class RunScheduleOnRequest
{
    private const INTERVAL_SECONDS = 300;

    public function handle(Request $request, Closure $next): Response
    {
        return $next($request);
    }

    public function terminate(Request $request, Response $response): void
    {
        if (! config('app.schedule_on_request')) {
            return;
        }

        // Cache::add n'ecrit que si la cle est absente : une seule execution par intervalle
        if (Cache::add('schedule-on-request', true, self::INTERVAL_SECONDS)) {
            rescue(fn () => Artisan::call('orders:cancel-stale'));
        }

        if (Cache::add('purge-paniers-on-request', true, now()->addDay())) {
            rescue(fn () => Artisan::call('carts:purge-guests'));
        }
    }
}
