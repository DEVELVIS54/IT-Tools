<?php

use App\Http\Controllers\Api\V1\Auth\AuthController;
use App\Http\Controllers\Api\V1\Auth\PasswordResetController;
use App\Http\Controllers\Api\V1\Auth\VerifyEmailController;
use App\Support\ApiResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

/*
| API IT Tools : toutes les routes sont versionnées sous /api/v1
| Format de réponse unique : { data, message, errors }
*/
Route::prefix('v1')->group(function () {

    Route::get('/health', function () {
        $mysql = rescue(fn () => (bool) DB::connection()->getPdo(), false, false);
        $mongodb = rescue(function () {
            DB::connection('mongodb')->table('navigation_events')->limit(1)->get();

            return true;
        }, false, false);

        return ApiResponse::success([
            'status' => ($mysql && $mongodb) ? 'ok' : 'degrade',
            'time' => now()->toIso8601String(),
            'mysql' => $mysql,
            'mongodb' => $mongodb,
        ], 'API IT Tools opérationnelle');
    });

    /* ---------- Authentification (J2) ---------- */
    Route::prefix('auth')->group(function () {
        Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:register');
        Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:login');
        Route::post('/forgot-password', [PasswordResetController::class, 'sendLink'])->middleware('throttle:password');
        Route::post('/reset-password', [PasswordResetController::class, 'reset'])->middleware('throttle:password');

        Route::get('/email/verify/{id}/{hash}', VerifyEmailController::class)
            ->whereNumber('id')
            ->middleware(['signed', 'throttle:6,1'])
            ->name('verification.verify');

        Route::middleware(['auth:sanctum', 'not.blocked'])->group(function () {
            Route::get('/me', [AuthController::class, 'me']);
            Route::post('/logout', [AuthController::class, 'logout']);
            Route::post('/email/verification-notification', [AuthController::class, 'resendVerification'])
                ->middleware('throttle:6,1');
        });
    });

    /* ---------- Espace administrateur ---------- */
    Route::middleware(['auth:sanctum', 'not.blocked', 'admin'])->prefix('admin')->group(function () {
        Route::get('/ping', fn () => ApiResponse::success(['role' => 'admin'], 'Accès administrateur autorisé.'));
    });
});
