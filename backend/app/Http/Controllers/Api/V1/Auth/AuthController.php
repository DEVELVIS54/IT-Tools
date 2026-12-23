<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Services\Cart\CartService;
use App\Support\ApiResponse;
use Illuminate\Auth\Events\Registered;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Log;

class AuthController extends Controller
{
    public function __construct(private readonly CartService $carts) {}

    public function register(RegisterRequest $request): JsonResponse
    {
        $user = User::query()->create($request->validated());
        $user->refresh(); // récupère role, is_blocked... (valeurs par défaut en base)

        // Envoie l'e-mail "Bienvenue + vérification de l'adresse" (file d'attente)
        event(new Registered($user));

        Auth::guard('web')->login($user);
        $request->session()->regenerate();

        Log::info('auth.register', ['user_id' => $user->id]);

        return $this->withGuestCart($request, $user, ApiResponse::success(
            new UserResource($user),
            'Compte créé. Un e-mail de confirmation vous a été envoyé.',
            201
        ));
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $user = $request->authenticate();
        $request->session()->regenerate(); // anti fixation de session

        if ($user->isAdmin()) {
            Log::info('auth.admin_login', ['user_id' => $user->id, 'ip' => $request->ip()]);
        }

        return $this->withGuestCart($request, $user, ApiResponse::success(new UserResource($user), 'Connexion réussie.'));
    }

    public function me(Request $request): JsonResponse
    {
        return ApiResponse::success(new UserResource($request->user()));
    }

    public function logout(Request $request): JsonResponse
    {
        Auth::guard('web')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return ApiResponse::success(null, 'Vous êtes déconnecté.');
    }

    /** Reprend le panier rempli avant la connexion, puis efface son cookie. */
    private function withGuestCart(Request $request, User $user, JsonResponse $response): JsonResponse
    {
        if ($this->carts->mergeGuest($request, $user)) {
            $response->withoutCookie(CartService::COOKIE);
        }

        return $response;
    }

    public function resendVerification(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        if ($user->hasVerifiedEmail()) {
            return ApiResponse::success(null, 'Votre adresse e-mail est déjà confirmée.');
        }

        $user->sendEmailVerificationNotification();

        return ApiResponse::success(null, 'Un nouvel e-mail de confirmation vous a été envoyé.');
    }
}
