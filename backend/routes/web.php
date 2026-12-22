<?php

use App\Http\Middleware\SecurityHeaders;
use Illuminate\Support\Facades\Route;

/*
| Application Angular servie par Laravel (deploiement Render : un seul service).
| Le build Angular est copie dans public/ ; son index.html est renomme app.html.
| Toute URL qui n'est pas une route de l'API renvoie app.html (routage cote client).
| En local (Docker), Angular est servi par ng serve : on garde la page par defaut.
*/
Route::get('/{chemin?}', function () {
    $spa = public_path('app.html');

    return is_file($spa)
        ? response()->file($spa, [
            'Cache-Control' => 'no-store',
            'Content-Security-Policy' => SecurityHeaders::CSP,
        ])
        : view('welcome');
})->where('chemin', '^(?!api/|sanctum/|broadcasting/|storage/|up$).*');
