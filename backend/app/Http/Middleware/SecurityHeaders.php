<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** En-têtes de sécurité posés sur toutes les réponses de Laravel. */
class SecurityHeaders
{
    /**
     * Politique de la page Angular (posée par routes/web.php sur app.html seulement,
     * pour ne pas casser les pages d'outils comme Telescope ou Pulse).
     * Styles « unsafe-inline » : Angular injecte les styles des composants.
     * Images https: : photos produits sur le stockage S3, dont l'adresse varie.
     */
    public const CSP = "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; "
        ."font-src 'self' https://fonts.gstatic.com; img-src 'self' data: blob: https:; "
        ."connect-src 'self' https://*.pusher.com wss://*.pusher.com; "
        ."object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'";

    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);

        $response->headers->add([
            'X-Content-Type-Options' => 'nosniff',
            'X-Frame-Options' => 'DENY',
            'Referrer-Policy' => 'strict-origin-when-cross-origin',
            'Permissions-Policy' => 'camera=(), microphone=(), geolocation=()',
        ]);

        if ($request->isSecure()) {
            $response->headers->set('Strict-Transport-Security', 'max-age=31536000');
        }

        return $response;
    }
}
