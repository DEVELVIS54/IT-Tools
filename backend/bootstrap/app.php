<?php

use App\Http\Middleware\EnsureUserIsAdmin;
use App\Http\Middleware\EnsureUserIsNotBlocked;
use App\Http\Middleware\RunScheduleOnRequest;
use App\Http\Middleware\SecurityHeaders;
use App\Support\ApiResponse;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\Request;
use Illuminate\Routing\Exceptions\InvalidSignatureException;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

$isApi = fn (Request $request): bool => $request->is('api/*') || $request->expectsJson();

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        channels: __DIR__.'/../routes/channels.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) use ($isApi): void {
        // Derriere le reverse proxy Caddy (qui termine le HTTPS) : on fait
        // confiance aux en-tetes X-Forwarded-* pour que Laravel sache que la
        // requete est en https (URLs, cookies securises, Sanctum).
        $middleware->trustProxies(at: '*');

        $middleware->append(SecurityHeaders::class);

        // Authentification SPA par cookie (Sanctum) + protection CSRF
        $middleware->statefulApi();

        // Limitation de débit globale de l'API (limiteur "api" dans AppServiceProvider)
        $middleware->throttleApi();

        // Taches periodiques sans planificateur (Render gratuit), si SCHEDULE_ON_REQUEST=true
        $middleware->appendToGroup('api', RunScheduleOnRequest::class);

        $middleware->alias([
            'admin' => EnsureUserIsAdmin::class,
            'not.blocked' => EnsureUserIsNotBlocked::class,
        ]);

        // API : jamais de redirection vers une page de connexion, on renvoie 401
        $middleware->redirectGuestsTo(fn (Request $request) => $isApi($request) ? null : '/');
    })
    ->withExceptions(function (Exceptions $exceptions) use ($isApi): void {
        $exceptions->shouldRenderJsonWhen(fn (Request $request) => $isApi($request));

        // 422 : erreurs de validation (ou 429 si trop de tentatives de connexion)
        $exceptions->render(function (ValidationException $e, Request $request) use ($isApi) {
            if (! $isApi($request)) {
                return null;
            }

            $message = $e->status === 429 ? collect($e->errors())->flatten()->first() : 'Les données envoyées sont invalides.';

            return ApiResponse::error($message, $e->errors(), $e->status);
        });

        // 401 : non connecté
        $exceptions->render(function (AuthenticationException $e, Request $request) use ($isApi) {
            return $isApi($request) ? ApiResponse::error('Vous devez être connecté.', null, 401) : null;
        });

        // 403, 404, 405, 419, 429, 503...
        $exceptions->render(function (HttpExceptionInterface $e, Request $request) use ($isApi) {
            if (! $isApi($request)) {
                return null;
            }

            $status = $e->getStatusCode();
            $own = $e->getMessage();
            $message = match (true) {
                $e instanceof InvalidSignatureException => 'Ce lien est invalide ou a expiré.',
                $status === 403 && $own !== '' && ! str_starts_with($own, 'This action') => $own,
                $status === 403 => 'Action non autorisée.',
                $status === 404 => 'Ressource introuvable.',
                $status === 405 => 'Méthode non autorisée.',
                $status === 419 => 'Votre session a expiré. Rechargez la page.',
                $status === 429 => 'Trop de requêtes. Patientez un instant avant de réessayer.',
                $status === 503 => 'Le site est en maintenance. Revenez dans quelques minutes.',
                default => 'La requête n\'a pas pu aboutir.',
            };

            return ApiResponse::error($message, null, $status)->withHeaders($e->getHeaders());
        });

        // 500 en production : jamais de détail technique
        $exceptions->render(function (Throwable $e, Request $request) use ($isApi) {
            if (! $isApi($request) || config('app.debug') || $e instanceof HttpResponseException) {
                return null;
            }

            return ApiResponse::error('Erreur interne du serveur. Réessayez plus tard.', null, 500);
        });
    })->create();
