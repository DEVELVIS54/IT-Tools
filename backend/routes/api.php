<?php

use App\Http\Controllers\Api\V1\Admin\AdminBrandController;
use App\Http\Controllers\Api\V1\Admin\AdminCategoryController;
use App\Http\Controllers\Api\V1\Admin\AdminProductController;
use App\Http\Controllers\Api\V1\Admin\AdminChatController;
use App\Http\Controllers\Api\V1\Admin\AdminCustomerController;
use App\Http\Controllers\Api\V1\Admin\AdminDashboardController;
use App\Http\Controllers\Api\V1\Admin\AdminOrderController;
use App\Http\Controllers\Api\V1\Admin\AdminPaymentController;
use App\Http\Controllers\Api\V1\Admin\AdminProductImageController;
use App\Http\Controllers\Api\V1\AddressController;
use App\Http\Controllers\Api\V1\Auth\AuthController;
use App\Http\Controllers\Api\V1\Auth\PasswordResetController;
use App\Http\Controllers\Api\V1\Auth\VerifyEmailController;
use App\Http\Controllers\Api\V1\BrandController;
use App\Http\Controllers\Api\V1\CartController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\EventController;
use App\Http\Controllers\Api\V1\ChatController;
use App\Http\Controllers\Api\V1\FavoriteController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\ProductController;
use App\Http\Controllers\Api\V1\RecommendationController;
use App\Http\Controllers\Api\V1\PaymentController;
use App\Http\Controllers\Api\V1\ProfileController;
use App\Http\Controllers\Api\V1\Admin\AdminSettingsController;
use App\Http\Controllers\Api\V1\SettingsController;
use App\Http\Controllers\Api\V1\WebhookController;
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

    // Paramètres publics de la boutique (contact, livraison, bandeau)
    Route::get('/settings', [SettingsController::class, 'public']);

    /* ---------- Authentification (J2) ---------- */
    Route::prefix('auth')->group(function () {
        Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:register');
        Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:login');
        Route::post('/forgot-password', [PasswordResetController::class, 'sendLink'])->middleware('throttle:password');
        Route::post('/reset-password', [PasswordResetController::class, 'reset'])->middleware('throttle:password');

        Route::get('/email/verify/{id}/{hash}', VerifyEmailController::class)
            ->whereNumber('id')
            ->middleware(['signed', 'throttle:verification'])
            ->name('verification.verify');

        Route::middleware(['auth:sanctum', 'not.blocked'])->group(function () {
            Route::get('/me', [AuthController::class, 'me']);
            Route::post('/logout', [AuthController::class, 'logout']);
            Route::post('/email/verification-notification', [AuthController::class, 'resendVerification'])
                ->middleware('throttle:verification');
        });
    });

    /* ---------- Catalogue public (J3 / J4) ---------- */
    Route::get('/categories', [CategoryController::class, 'index']);
    Route::get('/categories/{slug}', [CategoryController::class, 'show']);
    Route::get('/brands', [BrandController::class, 'index']);
    Route::get('/products', [ProductController::class, 'index']);
    Route::get('/products/{slug}', [ProductController::class, 'show']);
    Route::get('/products/{slug}/related', [RecommendationController::class, 'related']);
    Route::get('/recommendations', [RecommendationController::class, 'forYou']);
    Route::get('/search/suggestions', [RecommendationController::class, 'suggestions']);
    Route::post('/events', [EventController::class, 'track'])->middleware('throttle:events');

    /* ---------- Panier (J5, client connecté OU invité via cookie) ---------- */
    Route::prefix('cart')->group(function () {
        Route::get('/', [CartController::class, 'show']);
        Route::post('/items', [CartController::class, 'add'])->middleware('throttle:cart');
        Route::put('/items/{product}', [CartController::class, 'update'])->whereNumber('product');
        Route::delete('/items/{product}', [CartController::class, 'remove'])->whereNumber('product');
        Route::delete('/', [CartController::class, 'clear']);
    });

    /* ---------- Espace client connecté (J4 / J5) ---------- */
    Route::middleware(['auth:sanctum', 'not.blocked'])->group(function () {
        // Favoris
        Route::get('/favorites', [FavoriteController::class, 'index']);
        Route::get('/favorites/ids', [FavoriteController::class, 'ids']);
        Route::post('/favorites/{product}', [FavoriteController::class, 'store']);
        Route::delete('/favorites/{product}', [FavoriteController::class, 'destroy']);

        // Adresses
        Route::get('/addresses', [AddressController::class, 'index']);
        Route::post('/addresses', [AddressController::class, 'store']);
        Route::put('/addresses/{address}', [AddressController::class, 'update'])->whereNumber('address');
        Route::patch('/addresses/{address}/default', [AddressController::class, 'setDefault'])->whereNumber('address');
        Route::delete('/addresses/{address}', [AddressController::class, 'destroy'])->whereNumber('address');

        // Profil
        Route::put('/profile', [ProfileController::class, 'update'])->middleware('throttle:profile');
        Route::put('/profile/password', [ProfileController::class, 'updatePassword'])->middleware('throttle:profile');

        // Commandes
        Route::get('/orders', [OrderController::class, 'index']);
        Route::post('/orders', [OrderController::class, 'store'])->middleware('throttle:orders');
        Route::get('/orders/{order}', [OrderController::class, 'show'])->whereNumber('order');
        Route::post('/cart/promo', [OrderController::class, 'checkPromo']);

        // Paiement (J6)
        Route::post('/orders/{order}/pay', [PaymentController::class, 'pay'])->whereNumber('order');
        Route::get('/orders/{order}/payment-status', [PaymentController::class, 'status'])->whereNumber('order');

        // Chat client (J7)
        Route::get('/chat', [ChatController::class, 'show']);
        Route::post('/chat', [ChatController::class, 'send']);
    });

    /* ---------- Webhook FedaPay (public, signe) ---------- */
    Route::post('/webhooks/fedapay', [WebhookController::class, 'fedapay'])->middleware('throttle:60,1');

    /* ---------- Espace administrateur (J3) ---------- */
    Route::middleware(['auth:sanctum', 'not.blocked', 'admin'])->prefix('admin')->group(function () {
        Route::get('/ping', fn () => ApiResponse::success(['role' => 'admin'], 'Accès administrateur autorisé.'));

        // Chat admin (J7)
        Route::get('/chat/conversations', [AdminChatController::class, 'index']);
        Route::get('/chat/conversations/{conversation}', [AdminChatController::class, 'show'])->whereNumber('conversation');
        Route::post('/chat/conversations/{conversation}/reply', [AdminChatController::class, 'reply'])->whereNumber('conversation');

        // Tableau de bord, commandes, clients, paiements (J8)
        Route::get('/dashboard', [AdminDashboardController::class, 'index']);
        Route::get('/orders', [AdminOrderController::class, 'index']);
        Route::get('/orders/{order}', [AdminOrderController::class, 'show'])->whereNumber('order');
        Route::patch('/orders/{order}/status', [AdminOrderController::class, 'updateStatus'])->whereNumber('order');
        Route::get('/customers', [AdminCustomerController::class, 'index']);
        Route::get('/customers/{customer}', [AdminCustomerController::class, 'show'])->whereNumber('customer');
        Route::patch('/customers/{customer}/block', [AdminCustomerController::class, 'toggleBlock'])->whereNumber('customer');
        Route::get('/payments', [AdminPaymentController::class, 'index']);

        Route::get('/categories', [AdminCategoryController::class, 'index']);
        Route::post('/categories', [AdminCategoryController::class, 'store']);
        Route::put('/categories/{category}', [AdminCategoryController::class, 'update']);
        Route::delete('/categories/{category}', [AdminCategoryController::class, 'destroy']);

        Route::get('/settings', [AdminSettingsController::class, 'show']);
        Route::put('/settings', [AdminSettingsController::class, 'update']);
        Route::get('/brands', [AdminBrandController::class, 'index']);
        Route::post('/brands', [AdminBrandController::class, 'store']);
        Route::put('/brands/{brand}', [AdminBrandController::class, 'update']);
        Route::delete('/brands/{brand}', [AdminBrandController::class, 'destroy']);

        Route::get('/products', [AdminProductController::class, 'index']);
        Route::post('/products', [AdminProductController::class, 'store']);
        Route::get('/products/{product}', [AdminProductController::class, 'show']);
        Route::put('/products/{product}', [AdminProductController::class, 'update']);
        Route::patch('/products/{product}/stock', [AdminProductController::class, 'updateStock']);
        Route::delete('/products/{product}', [AdminProductController::class, 'destroy']);
        Route::post('/products/{id}/restore', [AdminProductController::class, 'restore']);

        Route::post('/products/{product}/images', [AdminProductImageController::class, 'store']);
        Route::put('/products/{product}/images/reorder', [AdminProductImageController::class, 'reorder']);
        Route::delete('/products/{product}/images/{image}', [AdminProductImageController::class, 'destroy']);
    });
});
