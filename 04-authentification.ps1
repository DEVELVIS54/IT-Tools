# =====================================================================
#  IT Tools - J2 - Script 04 : authentification
#  Laravel : inscription, connexion, deconnexion, verification e-mail,
#            mot de passe oublie, roles client/admin, compte bloque,
#            limitation des tentatives, erreurs JSON uniformes, tests
#  Angular : service d'authentification, guards, intercepteur, pages
#            connexion / inscription / mot de passe / mon compte / admin
#  Lancement :
#    powershell -ExecutionPolicy Bypass -File .\04-authentification.ps1
#    (option) -Root "D:\Projets\it-tools"
# =====================================================================
param(
    [string]$Root = (Join-Path $env:USERPROFILE 'Projets\it-tools')
)
$ErrorActionPreference = 'Stop'

function Titre($t) { Write-Host "`n=== $t ===" -ForegroundColor Green }
function Info($t)  { Write-Host "  $t" -ForegroundColor Gray }
function Alerte($t){ Write-Host "  ! $t" -ForegroundColor Yellow }
function Check($quoi) { if ($LASTEXITCODE -ne 0) { throw "Echec : $quoi (code $LASTEXITCODE)" } }

function Write-Fichier {
    param([string]$Chemin, [string]$Contenu)
    $full = Join-Path $Root $Chemin
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $Contenu = $Contenu -replace "`r`n", "`n"
    if (-not $Contenu.EndsWith("`n")) { $Contenu += "`n" }
    [System.IO.File]::WriteAllText($full, $Contenu, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  ecrit : $Chemin" -ForegroundColor DarkGray
}

# --- 0. Verifications ------------------------------------------------
Titre "Verifications"
if (-not (Test-Path (Join-Path $Root 'backend\artisan'))) { throw "Projet introuvable dans $Root : lancez d'abord les scripts 02 et 03." }
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker ne repond pas : ouvrez Docker Desktop et attendez 'Engine running'." }
Set-Location $Root
Info "Projet : $Root"

# --- 1. Branche Git ---------------------------------------------------
Titre "Branche feature/authentification"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J2" }
git checkout -q develop
Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/authentification
if ($LASTEXITCODE -eq 0) { git checkout -q feature/authentification } else { git checkout -q -b feature/authentification }
Check "creation de la branche"
Info "Branche courante : $(git branch --show-current)"

# =====================================================================
Titre "Back-end Laravel"
# =====================================================================
Write-Fichier 'backend/app/Http/Controllers/Api/V1/Auth/AuthController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Auth\Events\Registered;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Log;

class AuthController extends Controller
{
    public function register(RegisterRequest $request): JsonResponse
    {
        $user = User::query()->create($request->validated());
        $user->refresh(); // récupère role, is_blocked... (valeurs par défaut en base)

        // Envoie l'e-mail "Bienvenue + vérification de l'adresse" (file d'attente)
        event(new Registered($user));

        Auth::guard('web')->login($user);
        $request->session()->regenerate();

        Log::info('auth.register', ['user_id' => $user->id]);

        return ApiResponse::success(
            new UserResource($user),
            'Compte créé. Un e-mail de confirmation vous a été envoyé.',
            201
        );
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $user = $request->authenticate();
        $request->session()->regenerate(); // anti fixation de session

        if ($user->isAdmin()) {
            Log::info('auth.admin_login', ['user_id' => $user->id, 'ip' => $request->ip()]);
        }

        return ApiResponse::success(new UserResource($user), 'Connexion réussie.');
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
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Auth/PasswordResetController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\ForgotPasswordRequest;
use App\Http\Requests\Auth\ResetPasswordRequest;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;

class PasswordResetController extends Controller
{
    public function sendLink(ForgotPasswordRequest $request): JsonResponse
    {
        $status = Password::broker()->sendResetLink($request->only('email'));

        if ($status === Password::RESET_THROTTLED) {
            return ApiResponse::error(__($status), ['email' => [__($status)]], 429);
        }

        // Même réponse que l'adresse existe ou non : on ne révèle pas les comptes existants
        return ApiResponse::success(null, __('passwords.sent_generic'));
    }

    public function reset(ResetPasswordRequest $request): JsonResponse
    {
        $status = Password::broker()->reset(
            $request->only('email', 'password', 'password_confirmation', 'token'),
            function (User $user, string $password): void {
                $user->forceFill([
                    'password' => $password, // haché par le cast "hashed"
                    'remember_token' => Str::random(60),
                ])->save();

                // Déconnecte toutes les sessions ouvertes de ce compte
                DB::table('sessions')->where('user_id', $user->id)->delete();

                event(new PasswordReset($user));
            }
        );

        if ($status !== Password::PASSWORD_RESET) {
            return ApiResponse::error(__($status), ['email' => [__($status)]], 422);
        }

        return ApiResponse::success(null, __($status));
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Auth/VerifyEmailController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Auth\Events\Verified;
use Illuminate\Http\RedirectResponse;

/**
 * Lien de l'e-mail de bienvenue (URL signée, valable 60 min).
 * Fonctionne même si l'utilisateur n'est pas connecté dans ce navigateur.
 */
class VerifyEmailController extends Controller
{
    public function __invoke(int $id, string $hash): RedirectResponse
    {
        $user = User::query()->findOrFail($id);

        abort_unless(hash_equals(sha1($user->getEmailForVerification()), $hash), 403, 'Lien de vérification invalide.');

        if (! $user->hasVerifiedEmail()) {
            $user->markEmailAsVerified();
            event(new Verified($user));
        }

        return redirect()->away(config('ittools.frontend_url').'/connexion?verifie=1');
    }
}
'@

Write-Fichier 'backend/app/Http/Middleware/EnsureUserIsAdmin.php' @'
<?php

namespace App\Http\Middleware;

use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureUserIsAdmin
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if (! $user || ! $user->isAdmin()) {
            return ApiResponse::error('Accès réservé aux administrateurs.', null, 403);
        }

        return $next($request);
    }
}
'@

Write-Fichier 'backend/app/Http/Middleware/EnsureUserIsNotBlocked.php' @'
<?php

namespace App\Http\Middleware;

use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

/** Un compte bloqué par l'admin est déconnecté à sa prochaine requête. */
class EnsureUserIsNotBlocked
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user && $user->is_blocked) {
            Auth::guard('web')->logout();
            if ($request->hasSession()) {
                $request->session()->invalidate();
                $request->session()->regenerateToken();
            }

            return ApiResponse::error(__('auth.blocked'), null, 403);
        }

        return $next($request);
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Auth/ForgotPasswordRequest.php' @'
<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;

class ForgotPasswordRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['email' => mb_strtolower(trim((string) $this->input('email')))]);
    }

    public function rules(): array
    {
        return [
            'email' => ['required', 'string', 'email'],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Auth/LoginRequest.php' @'
<?php

namespace App\Http\Requests\Auth;

use App\Models\User;
use Illuminate\Auth\Events\Lockout;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class LoginRequest extends FormRequest
{
    private const MAX_ATTEMPTS = 5;

    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['email' => mb_strtolower(trim((string) $this->input('email')))]);
    }

    public function rules(): array
    {
        return [
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string'],
            'remember' => ['sometimes', 'boolean'],
        ];
    }

    /**
     * Vérifie les identifiants (session web), bloque après 5 échecs par e-mail + IP.
     *
     * @throws ValidationException
     */
    public function authenticate(): User
    {
        $this->ensureIsNotRateLimited();

        $credentials = $this->only('email', 'password');
        if (! Auth::guard('web')->attempt($credentials, $this->boolean('remember'))) {
            RateLimiter::hit($this->throttleKey(), 60);

            throw ValidationException::withMessages(['email' => __('auth.failed')]);
        }

        RateLimiter::clear($this->throttleKey());

        /** @var User $user */
        $user = Auth::guard('web')->user();

        if ($user->is_blocked) {
            Auth::guard('web')->logout();

            throw ValidationException::withMessages(['email' => __('auth.blocked')]);
        }

        return $user;
    }

    /**
     * @throws ValidationException
     */
    private function ensureIsNotRateLimited(): void
    {
        if (! RateLimiter::tooManyAttempts($this->throttleKey(), self::MAX_ATTEMPTS)) {
            return;
        }

        event(new Lockout($this));

        $seconds = RateLimiter::availableIn($this->throttleKey());

        throw ValidationException::withMessages([
            'email' => __('auth.throttle', ['seconds' => $seconds, 'minutes' => (int) ceil($seconds / 60)]),
        ])->status(429);
    }

    private function throttleKey(): string
    {
        return Str::transliterate(Str::lower((string) $this->input('email')).'|'.$this->ip());
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Auth/RegisterRequest.php' @'
<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rules\Password;

class RegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge([
            'email' => mb_strtolower(trim((string) $this->input('email'))),
            'first_name' => trim((string) $this->input('first_name')),
            'last_name' => trim((string) $this->input('last_name')),
            'phone' => $this->filled('phone') ? trim((string) $this->input('phone')) : null,
        ]);
    }

    public function rules(): array
    {
        return [
            'first_name' => ['required', 'string', 'max:80'],
            'last_name' => ['required', 'string', 'max:80'],
            'email' => ['required', 'string', 'email', 'max:255', 'unique:users,email'],
            'phone' => ['nullable', 'string', 'max:30', 'regex:/^[0-9+\s().-]{6,30}$/'],
            'password' => ['required', 'string', 'confirmed', Password::min(8)->letters()->numbers()],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Auth/ResetPasswordRequest.php' @'
<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rules\Password;

class ResetPasswordRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['email' => mb_strtolower(trim((string) $this->input('email')))]);
    }

    public function rules(): array
    {
        return [
            'token' => ['required', 'string'],
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string', 'confirmed', Password::min(8)->letters()->numbers()],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Resources/UserResource.php' @'
<?php

namespace App\Http\Resources;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin User
 */
class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'first_name' => $this->first_name,
            'last_name' => $this->last_name,
            'full_name' => $this->fullName(),
            'email' => $this->email,
            'phone' => $this->phone,
            'role' => $this->role->value,
            'is_admin' => $this->isAdmin(),
            'email_verified' => $this->email_verified_at !== null,
            'personalization_consent' => $this->personalization_consent,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
'@

Write-Fichier 'backend/app/Models/User.php' @'
<?php

namespace App\Models;

use App\Enums\UserRole;
use App\Notifications\ResetPasswordNotification;
use App\Notifications\VerifyEmailNotification;
use Database\Factories\UserFactory;
use Illuminate\Contracts\Auth\MustVerifyEmail;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable implements MustVerifyEmail
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /** role et is_blocked ne sont PAS ici : impossible de les envoyer depuis un formulaire. */
    protected $fillable = [
        'first_name',
        'last_name',
        'email',
        'phone',
        'password',
        'email_preferences',
        'personalization_consent',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'role' => UserRole::class,
            'is_blocked' => 'boolean',
            'email_preferences' => 'array',
            'personalization_consent' => 'boolean',
        ];
    }

    public function isAdmin(): bool
    {
        return $this->role === UserRole::Admin;
    }

    public function fullName(): string
    {
        return trim($this->first_name.' '.$this->last_name);
    }

    /** E-mail "Bienvenue + vérification" en français, via la file d'attente. */
    public function sendEmailVerificationNotification(): void
    {
        $this->notify(new VerifyEmailNotification);
    }

    /** Lien de réinitialisation qui pointe vers la page Angular. */
    public function sendPasswordResetNotification(#[\SensitiveParameter] $token): void
    {
        $this->notify(new ResetPasswordNotification($token));
    }

    public function addresses(): HasMany
    {
        return $this->hasMany(Address::class);
    }

    public function defaultAddress(): HasOne
    {
        return $this->hasOne(Address::class)->where('is_default', true);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function cart(): HasOne
    {
        return $this->hasOne(Cart::class);
    }

    public function favorites(): BelongsToMany
    {
        return $this->belongsToMany(Product::class, 'favorites')->withTimestamps();
    }

    public function conversation(): HasOne
    {
        return $this->hasOne(Conversation::class);
    }
}
'@

Write-Fichier 'backend/app/Notifications/ResetPasswordNotification.php' @'
<?php

namespace App\Notifications;

use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;

/** Lien de réinitialisation vers la page Angular /reinitialiser-mot-de-passe. */
class ResetPasswordNotification extends ResetPassword implements ShouldQueue
{
    use Queueable;

    public function toMail($notifiable): MailMessage
    {
        $url = config('ittools.frontend_url').'/reinitialiser-mot-de-passe?'.http_build_query([
            'token' => $this->token,
            'email' => $notifiable->getEmailForPasswordReset(),
        ]);

        $minutes = config('auth.passwords.'.config('auth.defaults.passwords').'.expire', 60);

        return (new MailMessage)
            ->subject('Réinitialisation de votre mot de passe IT Tools')
            ->greeting('Bonjour '.$notifiable->first_name.',')
            ->line('Vous avez demandé à changer votre mot de passe.')
            ->action('Choisir un nouveau mot de passe', $url)
            ->line("Ce lien est valable {$minutes} minutes.")
            ->line("Si vous n'êtes pas à l'origine de cette demande, ignorez cet e-mail : votre mot de passe reste inchangé.")
            ->salutation("L'équipe IT Tools");
    }
}
'@

Write-Fichier 'backend/app/Notifications/VerifyEmailNotification.php' @'
<?php

namespace App\Notifications;

use Illuminate\Auth\Notifications\VerifyEmail;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;

/** E-mail "Bienvenue + vérification de l'adresse" (envoyé via la file d'attente). */
class VerifyEmailNotification extends VerifyEmail implements ShouldQueue
{
    use Queueable;

    public function toMail($notifiable): MailMessage
    {
        $url = $this->verificationUrl($notifiable);

        return (new MailMessage)
            ->subject('Bienvenue sur IT Tools : confirmez votre adresse e-mail')
            ->greeting('Bonjour '.$notifiable->first_name.',')
            ->line('Bienvenue sur IT Tools ! Votre compte a bien été créé.')
            ->line('Pour pouvoir passer commande, confirmez votre adresse e-mail :')
            ->action('Confirmer mon adresse', $url)
            ->line('Ce lien est valable 60 minutes.')
            ->line("Si vous n'avez pas créé de compte, ignorez simplement cet e-mail.")
            ->salutation("L'équipe IT Tools");
    }
}
'@

Write-Fichier 'backend/app/Providers/AppServiceProvider.php' @'
<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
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

        $this->configureRateLimiting();
    }

    /** Limitation de débit (anti force brute), cahier des charges section 11. */
    private function configureRateLimiting(): void
    {
        RateLimiter::for('api', fn (Request $request) => Limit::perMinute(120)
            ->by($request->user()?->id ?: $request->ip()));

        RateLimiter::for('login', fn (Request $request) => Limit::perMinute(10)->by($request->ip()));

        RateLimiter::for('register', fn (Request $request) => Limit::perMinute(5)->by($request->ip()));

        RateLimiter::for('password', fn (Request $request) => [
            Limit::perMinute(5)->by($request->ip()),
            Limit::perHour(10)->by('pwd|'.mb_strtolower((string) $request->input('email'))),
        ]);
    }
}
'@

Write-Fichier 'backend/app/Support/ApiResponse.php' @'
<?php

namespace App\Support;

use Illuminate\Http\JsonResponse;

/**
 * Format de réponse unique de l'API : { data, message, errors }.
 */
final class ApiResponse
{
    public static function success(mixed $data = null, ?string $message = null, int $status = 200): JsonResponse
    {
        return response()->json([
            'data' => $data,
            'message' => $message,
            'errors' => null,
        ], $status);
    }

    /**
     * @param  array<string, list<string>>|null  $errors
     */
    public static function error(string $message, ?array $errors = null, int $status = 400): JsonResponse
    {
        return response()->json([
            'data' => null,
            'message' => $message,
            'errors' => $errors,
        ], $status);
    }
}
'@

Write-Fichier 'backend/bootstrap/app.php' @'
<?php

use App\Http\Middleware\EnsureUserIsAdmin;
use App\Http\Middleware\EnsureUserIsNotBlocked;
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
        // Authentification SPA par cookie (Sanctum) + protection CSRF
        $middleware->statefulApi();

        // Limitation de débit globale de l'API (limiteur "api" dans AppServiceProvider)
        $middleware->throttleApi();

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
'@

Write-Fichier 'backend/config/ittools.php' @'
<?php

return [
    // URL du site Angular (liens des e-mails, redirections)
    'frontend_url' => rtrim(env('FRONTEND_URL', 'http://localhost:4200'), '/'),
];
'@

Write-Fichier 'backend/database/factories/UserFactory.php' @'
<?php

namespace Database\Factories;

use App\Enums\UserRole;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    protected static ?string $password;

    public function definition(): array
    {
        return [
            'first_name' => fake()->firstName(),
            'last_name' => fake()->lastName(),
            'email' => fake()->unique()->safeEmail(),
            'phone' => '+226 '.fake()->numerify('## ## ## ##'),
            'email_verified_at' => now(),
            'password' => static::$password ??= Hash::make('password'),
            'role' => UserRole::Client,
            'is_blocked' => false,
            'personalization_consent' => false,
            'remember_token' => Str::random(10),
        ];
    }

    public function unverified(): static
    {
        return $this->state(fn () => ['email_verified_at' => null]);
    }

    public function admin(): static
    {
        return $this->state(fn () => ['role' => UserRole::Admin]);
    }

    public function blocked(): static
    {
        return $this->state(fn () => ['is_blocked' => true]);
    }
}
'@

Write-Fichier 'backend/lang/fr.json' @'
{
    "Hello!": "Bonjour !",
    "Whoops!": "Oups !",
    "Regards,": "Cordialement,",
    "If you're having trouble clicking the \":actionText\" button, copy and paste the URL below\ninto your web browser:": "Si le bouton « :actionText » ne fonctionne pas, copiez et collez l'adresse ci-dessous\ndans votre navigateur :",
    "All rights reserved.": "Tous droits réservés."
}
'@

Write-Fichier 'backend/lang/fr/auth.php' @'
<?php

return [
    'failed' => 'Adresse e-mail ou mot de passe incorrect.',
    'password' => 'Le mot de passe est incorrect.',
    'throttle' => 'Trop de tentatives de connexion. Réessayez dans :seconds secondes.',
    'blocked' => 'Ce compte est bloqué. Contactez le support IT Tools.',
];
'@

Write-Fichier 'backend/lang/fr/passwords.php' @'
<?php

return [
    'reset' => 'Votre mot de passe a été réinitialisé.',
    'sent' => 'Le lien de réinitialisation vous a été envoyé par e-mail.',
    'sent_generic' => 'Si un compte existe avec cette adresse, un lien de réinitialisation vient de lui être envoyé.',
    'throttled' => 'Veuillez patienter avant de redemander un lien.',
    'token' => 'Ce lien de réinitialisation est invalide ou a expiré.',
    'user' => 'Ce lien de réinitialisation est invalide ou a expiré.',
];
'@

Write-Fichier 'backend/lang/fr/validation.php' @'
<?php

return [
    'accepted' => 'Le champ :attribute doit être accepté.',
    'array' => 'Le champ :attribute doit être une liste.',
    'boolean' => 'Le champ :attribute doit être vrai ou faux.',
    'confirmed' => 'La confirmation du champ :attribute ne correspond pas.',
    'date' => 'Le champ :attribute doit être une date valide.',
    'email' => 'Le champ :attribute doit être une adresse e-mail valide.',
    'exists' => 'La valeur du champ :attribute est invalide.',
    'image' => 'Le champ :attribute doit être une image.',
    'in' => 'La valeur du champ :attribute est invalide.',
    'integer' => 'Le champ :attribute doit être un nombre entier.',
    'max' => [
        'numeric' => 'Le champ :attribute ne doit pas dépasser :max.',
        'file' => 'Le fichier :attribute ne doit pas dépasser :max Ko.',
        'string' => 'Le champ :attribute ne doit pas dépasser :max caractères.',
        'array' => 'Le champ :attribute ne doit pas contenir plus de :max éléments.',
    ],
    'mimes' => 'Le champ :attribute doit être un fichier de type : :values.',
    'min' => [
        'numeric' => 'Le champ :attribute doit être au moins :min.',
        'file' => 'Le fichier :attribute doit faire au moins :min Ko.',
        'string' => 'Le champ :attribute doit contenir au moins :min caractères.',
        'array' => 'Le champ :attribute doit contenir au moins :min éléments.',
    ],
    'numeric' => 'Le champ :attribute doit être un nombre.',
    'password' => [
        'letters' => 'Le :attribute doit contenir au moins une lettre.',
        'mixed' => 'Le :attribute doit contenir au moins une majuscule et une minuscule.',
        'numbers' => 'Le :attribute doit contenir au moins un chiffre.',
        'symbols' => 'Le :attribute doit contenir au moins un symbole.',
        'uncompromised' => 'Ce :attribute est apparu dans une fuite de données. Choisissez-en un autre.',
    ],
    'regex' => 'Le format du champ :attribute est invalide.',
    'required' => 'Le champ :attribute est obligatoire.',
    'string' => 'Le champ :attribute doit être un texte.',
    'unique' => 'Ce :attribute est déjà utilisé.',
    'uuid' => 'Le champ :attribute doit être un UUID valide.',

    'attributes' => [
        'first_name' => 'prénom',
        'last_name' => 'nom',
        'email' => 'adresse e-mail',
        'phone' => 'téléphone',
        'password' => 'mot de passe',
        'token' => 'jeton',
    ],
];
'@

Write-Fichier 'backend/phpunit.xml' @'
<?xml version="1.0" encoding="UTF-8"?>
<phpunit xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:noNamespaceSchemaLocation="vendor/phpunit/phpunit/phpunit.xsd"
         bootstrap="vendor/autoload.php"
         colors="true">
    <testsuites>
        <testsuite name="Unit">
            <directory>tests/Unit</directory>
        </testsuite>
        <testsuite name="Feature">
            <directory>tests/Feature</directory>
        </testsuite>
    </testsuites>
    <source>
        <include>
            <directory>app</directory>
        </include>
    </source>
    <php>
        <!-- Base de test séparée : SQLite en mémoire, jamais la base MySQL de développement -->
        <env name="APP_ENV" value="testing" force="true"/>
        <env name="APP_MAINTENANCE_DRIVER" value="file" force="true"/>
        <env name="BCRYPT_ROUNDS" value="4" force="true"/>
        <env name="BROADCAST_CONNECTION" value="null" force="true"/>
        <env name="CACHE_STORE" value="array" force="true"/>
        <env name="DB_CONNECTION" value="sqlite" force="true"/>
        <env name="DB_DATABASE" value=":memory:" force="true"/>
        <env name="MAIL_MAILER" value="array" force="true"/>
        <env name="QUEUE_CONNECTION" value="sync" force="true"/>
        <env name="SESSION_DRIVER" value="array" force="true"/>
        <env name="MONGODB_DATABASE" value="it_tools_test" force="true"/>
        <env name="PULSE_ENABLED" value="false" force="true"/>
        <env name="TELESCOPE_ENABLED" value="false" force="true"/>
    </php>
</phpunit>
'@

Write-Fichier 'backend/routes/api.php' @'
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
'@

Write-Fichier 'backend/tests/Feature/Auth/AdminAccessTest.php' @'
<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminAccessTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200']]);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    public function test_un_visiteur_ne_peut_pas_acceder_a_l_admin(): void
    {
        $this->getJson('/api/v1/admin/ping')->assertUnauthorized();
    }

    public function test_un_client_ne_peut_pas_acceder_a_l_admin(): void
    {
        $client = User::factory()->create();

        $this->actingAs($client, 'web')->getJson('/api/v1/admin/ping')
            ->assertForbidden()
            ->assertJsonPath('message', 'Accès réservé aux administrateurs.');
    }

    public function test_un_admin_accede_a_l_admin(): void
    {
        $admin = User::factory()->admin()->create();

        $this->actingAs($admin, 'web')->getJson('/api/v1/admin/ping')->assertOk();
    }

    public function test_un_compte_bloque_est_deconnecte(): void
    {
        $user = User::factory()->blocked()->create();

        $this->actingAs($user, 'web')->getJson('/api/v1/auth/me')
            ->assertForbidden()
            ->assertJsonPath('message', __('auth.blocked'));
    }
}
'@

Write-Fichier 'backend/tests/Feature/Auth/AuthTest.php' @'
<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use App\Notifications\ResetPasswordNotification;
use App\Notifications\VerifyEmailNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\URL;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'sanctum.stateful' => ['localhost:4200'],
            'ittools.frontend_url' => 'http://localhost:4200',
        ]);

        // Simule le front Angular (requêtes "stateful" avec session)
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    public function test_inscription_cree_le_compte_et_envoie_l_email_de_verification(): void
    {
        Notification::fake();

        $response = $this->postJson('/api/v1/auth/register', [
            'first_name' => 'Awa',
            'last_name' => 'Kaboré',
            'email' => 'AWA@Example.com',
            'phone' => '+226 70 00 00 00',
            'password' => 'MotDePasse1',
            'password_confirmation' => 'MotDePasse1',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.email', 'awa@example.com')
            ->assertJsonPath('data.role', 'client')
            ->assertJsonPath('data.email_verified', false)
            ->assertJsonPath('errors', null);

        $user = User::query()->where('email', 'awa@example.com')->firstOrFail();
        $this->assertAuthenticatedAs($user, 'web');
        $this->assertTrue(Hash::check('MotDePasse1', $user->password));
        Notification::assertSentTo($user, VerifyEmailNotification::class);
    }

    public function test_inscription_refuse_un_email_deja_utilise_et_un_mot_de_passe_faible(): void
    {
        User::factory()->create(['email' => 'deja@example.com']);

        $this->postJson('/api/v1/auth/register', [
            'first_name' => 'X',
            'last_name' => 'Y',
            'email' => 'deja@example.com',
            'password' => 'court',
            'password_confirmation' => 'court',
        ])->assertStatus(422)->assertJsonValidationErrors(['email', 'password']);
    }

    public function test_inscription_ne_permet_pas_de_devenir_admin(): void
    {
        $this->postJson('/api/v1/auth/register', [
            'first_name' => 'Pirate',
            'last_name' => 'Test',
            'email' => 'pirate@example.com',
            'password' => 'MotDePasse1',
            'password_confirmation' => 'MotDePasse1',
            'role' => 'admin',
            'is_blocked' => false,
        ])->assertCreated()->assertJsonPath('data.role', 'client');
    }

    public function test_connexion_avec_bons_identifiants(): void
    {
        $user = User::factory()->create(['password' => 'MotDePasse1']);

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'MotDePasse1'])
            ->assertOk()
            ->assertJsonPath('data.id', $user->id)
            ->assertJsonPath('message', 'Connexion réussie.');

        $this->assertAuthenticatedAs($user, 'web');
    }

    public function test_connexion_refusee_avec_mauvais_mot_de_passe(): void
    {
        $user = User::factory()->create(['password' => 'MotDePasse1']);

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'Mauvais1'])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['email']);

        $this->assertGuest('web');
    }

    public function test_un_compte_bloque_ne_peut_pas_se_connecter(): void
    {
        $user = User::factory()->blocked()->create(['password' => 'MotDePasse1']);

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'MotDePasse1'])
            ->assertStatus(422)
            ->assertJsonPath('errors.email.0', __('auth.blocked'));

        $this->assertGuest('web');
    }

    public function test_connexion_bloquee_apres_5_echecs(): void
    {
        $user = User::factory()->create(['password' => 'MotDePasse1']);

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'Mauvais1'])->assertStatus(422);
        }

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'MotDePasse1'])
            ->assertStatus(429);
    }

    public function test_me_renvoie_401_pour_un_visiteur(): void
    {
        $this->getJson('/api/v1/auth/me')
            ->assertUnauthorized()
            ->assertExactJson(['data' => null, 'message' => 'Vous devez être connecté.', 'errors' => null]);
    }

    public function test_me_renvoie_l_utilisateur_connecte(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'web')->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', $user->email)
            ->assertJsonPath('data.is_admin', false);
    }

    public function test_deconnexion(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'web')->postJson('/api/v1/auth/logout')->assertOk();

        $this->assertGuest('web');
    }

    public function test_lien_de_verification_confirme_l_adresse(): void
    {
        $user = User::factory()->unverified()->create();

        $url = URL::temporarySignedRoute('verification.verify', now()->addMinutes(60), [
            'id' => $user->id,
            'hash' => sha1($user->email),
        ]);

        $this->get($url)->assertRedirect('http://localhost:4200/connexion?verifie=1');

        $this->assertTrue($user->fresh()->hasVerifiedEmail());
    }

    public function test_lien_de_verification_falsifie_refuse(): void
    {
        $user = User::factory()->unverified()->create();

        $this->getJson("/api/v1/auth/email/verify/{$user->id}/".sha1($user->email).'?signature=faux')
            ->assertForbidden()
            ->assertJsonPath('message', 'Ce lien est invalide ou a expiré.');

        $this->assertFalse($user->fresh()->hasVerifiedEmail());
    }

    public function test_mot_de_passe_oublie_envoie_le_lien_sans_reveler_les_comptes(): void
    {
        Notification::fake();
        $user = User::factory()->create();

        $this->postJson('/api/v1/auth/forgot-password', ['email' => $user->email])->assertOk();
        Notification::assertSentTo($user, ResetPasswordNotification::class);

        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'inconnu@example.com'])
            ->assertOk()
            ->assertJsonPath('message', __('passwords.sent_generic'));
    }

    public function test_reinitialisation_du_mot_de_passe(): void
    {
        $user = User::factory()->create();
        $token = Password::broker()->createToken($user);

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => $token,
            'email' => $user->email,
            'password' => 'NouveauMdp9',
            'password_confirmation' => 'NouveauMdp9',
        ])->assertOk();

        $this->assertTrue(Hash::check('NouveauMdp9', $user->fresh()->password));
    }

    public function test_reinitialisation_refusee_avec_un_jeton_invalide(): void
    {
        $user = User::factory()->create();

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => 'jeton-invalide',
            'email' => $user->email,
            'password' => 'NouveauMdp9',
            'password_confirmation' => 'NouveauMdp9',
        ])->assertStatus(422);
    }
}
'@

# =====================================================================
Titre "Front-end Angular"
# =====================================================================
Write-Fichier 'frontend/src/app/admin/admin.routes.ts' @'
import { Routes } from '@angular/router';

/** Espace admin chargé à la demande (lazy loading). */
export const ADMIN_ROUTES: Routes = [
  {
    path: '',
    loadComponent: () => import('./tableau-de-bord/tableau-de-bord').then((m) => m.TableauDeBord),
    title: 'Administration | IT Tools',
  },
];
'@

Write-Fichier 'frontend/src/app/admin/tableau-de-bord/tableau-de-bord.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

/** Tableau de bord provisoire (complet au J8) : vérifie l'accès admin côté serveur. */
@Component({
  selector: 'app-tableau-de-bord',
  template: `
    <section class="admin">
      <h1>Administration</h1>
      <p>Connecté en tant que <strong>{{ auth.user()?.full_name }}</strong>.</p>
      <p class="check" [class.ok]="serverCheck() === 'ok'">
        Vérification serveur :
        {{ serverCheck() === 'ok' ? 'accès administrateur confirmé par Laravel' : serverCheck() }}
      </p>
      <p class="muted">Produits, commandes, clients et statistiques arrivent aux jours J3 et J8.</p>
    </section>
  `,
  styles: `
    .admin { max-width: 960px; margin: 48px auto; padding: 0 24px; }
    h1 { font-size: 2rem; font-weight: 800; margin: 0 0 16px; }
    .check { padding: 12px 0; border-top: 1px solid var(--itt-border); border-bottom: 1px solid var(--itt-border); }
    .check.ok { color: var(--itt-green); font-weight: 600; }
    .muted { color: var(--itt-muted); }
  `,
})
export class TableauDeBord implements OnInit {
  private readonly http = inject(HttpClient);
  protected readonly auth = inject(AuthService);
  protected readonly serverCheck = signal('vérification…');

  ngOnInit(): void {
    this.http.get<ApiResponse<unknown>>(`${environment.apiUrl}/admin/ping`).subscribe({
      next: () => this.serverCheck.set('ok'),
      error: (err) => this.serverCheck.set(extractApiError(err).message),
    });
  }
}
'@

Write-Fichier 'frontend/src/app/app.config.ts' @'
import {
  ApplicationConfig,
  inject,
  provideAppInitializer,
  provideBrowserGlobalErrorListeners,
} from '@angular/core';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import {
  provideHttpClient,
  withFetch,
  withInterceptors,
  withXsrfConfiguration,
} from '@angular/common/http';
import { routes } from './app.routes';
import { authInterceptor } from './core/interceptors/auth.interceptor';
import { AuthService } from './core/services/auth.service';

export const appConfig: ApplicationConfig = {
  providers: [
    provideBrowserGlobalErrorListeners(),
    provideRouter(routes, withComponentInputBinding()),
    provideHttpClient(
      withFetch(),
      withXsrfConfiguration({ cookieName: 'XSRF-TOKEN', headerName: 'X-XSRF-TOKEN' }),
      withInterceptors([authInterceptor]),
    ),
    // Récupère l'utilisateur connecté (cookie de session) avant le premier affichage
    provideAppInitializer(() => inject(AuthService).ensureLoaded()),
  ],
};
'@

Write-Fichier 'frontend/src/app/app.routes.ts' @'
import { Routes } from '@angular/router';
import { adminGuard, authGuard, guestGuard } from './core/guards/auth.guards';

export const routes: Routes = [
  {
    path: '',
    loadComponent: () => import('./catalogue/accueil/accueil').then((m) => m.Accueil),
    title: 'IT Tools : matériel informatique',
  },
  {
    path: 'connexion',
    canActivate: [guestGuard],
    loadComponent: () => import('./compte/connexion/connexion').then((m) => m.Connexion),
    title: 'Connexion | IT Tools',
  },
  {
    path: 'inscription',
    canActivate: [guestGuard],
    loadComponent: () => import('./compte/inscription/inscription').then((m) => m.Inscription),
    title: 'Créer un compte | IT Tools',
  },
  {
    path: 'mot-de-passe-oublie',
    canActivate: [guestGuard],
    loadComponent: () =>
      import('./compte/mot-de-passe-oublie/mot-de-passe-oublie').then((m) => m.MotDePasseOublie),
    title: 'Mot de passe oublié | IT Tools',
  },
  {
    path: 'reinitialiser-mot-de-passe',
    loadComponent: () =>
      import('./compte/reinitialiser-mot-de-passe/reinitialiser-mot-de-passe').then(
        (m) => m.ReinitialiserMotDePasse,
      ),
    title: 'Nouveau mot de passe | IT Tools',
  },
  {
    path: 'mon-compte',
    canActivate: [authGuard],
    loadComponent: () => import('./compte/mon-compte/mon-compte').then((m) => m.MonCompte),
    title: 'Mon compte | IT Tools',
  },
  {
    path: 'admin',
    canMatch: [adminGuard],
    loadChildren: () => import('./admin/admin.routes').then((m) => m.ADMIN_ROUTES),
  },
  { path: '**', redirectTo: '' },
];
'@

Write-Fichier 'frontend/src/app/app.spec.ts' @'
import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { provideHttpClientTesting } from '@angular/common/http/testing';
import { provideRouter } from '@angular/router';
import { App } from './app';

describe('App', () => {
  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [App],
      providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting()],
    }).compileComponents();
  });

  it("affiche l'en-tête avec les liens de connexion pour un visiteur", async () => {
    const fixture = TestBed.createComponent(App);
    await fixture.whenStable();
    const el = fixture.nativeElement as HTMLElement;
    expect(el.querySelector('app-header')).toBeTruthy();
    expect(el.textContent).toContain('Connexion');
    expect(el.textContent).toContain('Créer un compte');
  });
});
'@

Write-Fichier 'frontend/src/app/app.ts' @'
import { Component } from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { Header } from './shared/header/header';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, Header],
  template: `
    <app-header />
    <router-outlet />
  `,
})
export class App {}
'@

Write-Fichier 'frontend/src/app/catalogue/accueil/accueil.html' @'
<main class="j1">
  <h1>IT Tools<br /><span>Le matériel informatique qui vous suit</span></h1>

  @switch (status()) {
    @case ('chargement') {
      <p class="etat">Connexion à l'API…</p>
    }
    @case ('ok') {
      <ul class="checks">
        <li><span class="dot ok"></span> API Laravel : OK</li>
        <li><span class="dot" [class.ok]="health()?.mysql"></span> MySQL : {{ health()?.mysql ? 'OK' : 'KO' }}</li>
        <li><span class="dot" [class.ok]="health()?.mongodb"></span> MongoDB : {{ health()?.mongodb ? 'OK' : 'KO' }}</li>
      </ul>
    }
    @case ('erreur') {
      <p class="etat erreur">L'API ne répond pas. Vérifiez : docker compose ps</p>
    }
  }
</main>
'@

Write-Fichier 'frontend/src/app/catalogue/accueil/accueil.scss' @'
.j1 {
  max-width: 640px;
  margin: 64px auto;
  padding: 0 24px;
}

h1 {
  font-size: 2.4rem;
  font-weight: 800;
  line-height: 1.15;
  color: var(--itt-dark);

  span {
    color: var(--itt-green);
  }
}

.checks {
  list-style: none;
  padding: 24px;
  margin: 32px 0 16px;
  background: var(--itt-green-soft);
  border-radius: var(--itt-radius);

  li {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 8px 0;
    font-weight: 600;
  }
}

.dot {
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: var(--itt-status-cancelled);

  &.ok {
    background: var(--itt-green);
  }
}

.etat {
  color: var(--itt-muted);

  &.erreur {
    color: var(--itt-status-cancelled);
    font-weight: 600;
  }
}
'@

Write-Fichier 'frontend/src/app/catalogue/accueil/accueil.ts' @'
import { Component, inject, OnInit, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../../core/models/api';

interface Health {
  status: string;
  time: string;
  mysql: boolean;
  mongodb: boolean;
}

/** Page d'accueil provisoire (vraie page au J4) : vérifie que l'API répond. */
@Component({
  selector: 'app-accueil',
  templateUrl: './accueil.html',
  styleUrl: './accueil.scss',
})
export class Accueil implements OnInit {
  private readonly http = inject(HttpClient);

  protected readonly status = signal<'chargement' | 'ok' | 'erreur'>('chargement');
  protected readonly health = signal<Health | null>(null);

  ngOnInit(): void {
    this.http.get<ApiResponse<Health>>(`${environment.apiUrl}/health`).subscribe({
      next: (res) => {
        this.health.set(res.data);
        this.status.set('ok');
      },
      error: () => this.status.set('erreur'),
    });
  }
}
'@

Write-Fichier 'frontend/src/app/compte/auth-form.scss' @'
:host {
  display: block;
  padding: 48px 16px 80px;
}

.card {
  max-width: 460px;
  margin: 0 auto;
  padding: 40px clamp(20px, 5vw, 40px);
  border-radius: var(--itt-radius);
  background: var(--itt-white);
  box-shadow: var(--itt-shadow);
  border: 1px solid var(--itt-border);
}

h1 {
  margin: 0 0 8px;
  font-size: 1.8rem;
  font-weight: 800;
  line-height: 1.2;

  span {
    color: var(--itt-green);
  }
}

.sub {
  margin: 0 0 28px;
  color: var(--itt-muted);
}

form {
  display: grid;
  gap: 18px;
}

.row {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 14px;

  @media (max-width: 480px) {
    grid-template-columns: 1fr;
  }
}

label {
  display: grid;
  gap: 6px;
  font-weight: 600;
  font-size: 0.92rem;
}

input[type='text'],
input[type='email'],
input[type='tel'],
input[type='password'] {
  width: 100%;
  padding: 12px 16px;
  border: 1.5px solid var(--itt-border);
  border-radius: var(--itt-radius-sm);
  font: inherit;
  background: var(--itt-white);
  transition: border-color 0.2s;

  &:focus {
    outline: none;
    border-color: var(--itt-green);
  }

  &.invalid {
    border-color: var(--itt-status-cancelled);
  }
}

.check {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 500;
}

.field-error {
  color: var(--itt-status-cancelled);
  font-size: 0.82rem;
  font-weight: 500;
}

.alert {
  padding: 12px 16px;
  border-radius: var(--itt-radius-sm);
  font-weight: 500;
  font-size: 0.92rem;

  &.error {
    background: #fdecec;
    color: #a12f2f;
  }

  &.success {
    background: var(--itt-green-soft);
    color: var(--itt-green-dark);
  }
}

button[type='submit'] {
  width: 100%;
  margin-top: 4px;

  &:disabled {
    opacity: 0.6;
    cursor: not-allowed;
  }
}

.links {
  display: flex;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: 22px;
  font-size: 0.92rem;

  a {
    color: var(--itt-green);
    font-weight: 600;
  }
}

.infos {
  display: grid;
  grid-template-columns: 120px 1fr;
  gap: 10px 16px;
  margin: 28px 0 8px;
  padding-top: 20px;
  border-top: 1px solid var(--itt-border);

  dt {
    color: var(--itt-muted);
    font-weight: 600;
  }

  dd {
    margin: 0;
  }
}
'@

Write-Fichier 'frontend/src/app/compte/connexion/connexion.html' @'
<section class="card">
  <h1>Bon retour<br /><span>sur IT Tools</span></h1>
  <p class="sub">Connectez-vous pour suivre vos commandes.</p>

  @if (info) {
    <p class="alert success">{{ info }}</p>
  }
  @if (error()) {
    <p class="alert error" role="alert">{{ error() }}</p>
  }

  <form [formGroup]="form" (ngSubmit)="submit()" novalidate>
    <label>
      Adresse e-mail
      <input type="email" formControlName="email" autocomplete="email" [class.invalid]="invalid('email')" />
      @if (form.controls.email.touched && form.controls.email.invalid) {
        <span class="field-error">Saisissez une adresse e-mail valide.</span>
      }
    </label>

    <label>
      Mot de passe
      <input type="password" formControlName="password" autocomplete="current-password" [class.invalid]="invalid('password')" />
      @if (form.controls.password.touched && form.controls.password.invalid) {
        <span class="field-error">Saisissez votre mot de passe.</span>
      }
    </label>

    <label class="check">
      <input type="checkbox" formControlName="remember" />
      Rester connecté
    </label>

    <button type="submit" class="btn btn-primary" [disabled]="loading()">
      {{ loading() ? 'Connexion…' : 'Se connecter' }}
    </button>
  </form>

  <div class="links">
    <a routerLink="/mot-de-passe-oublie">Mot de passe oublié ?</a>
    <a routerLink="/inscription">Créer un compte</a>
  </div>
</section>
'@

Write-Fichier 'frontend/src/app/compte/connexion/connexion.ts' @'
import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError, safeReturnUrl } from '../../shared/utils/api-error';

@Component({
  selector: 'app-connexion',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './connexion.html',
  styleUrl: '../auth-form.scss',
})
export class Connexion {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);

  protected readonly form = inject(NonNullableFormBuilder).group({
    email: ['', [Validators.required, Validators.email]],
    password: ['', Validators.required],
    remember: [false],
  });

  protected readonly loading = signal(false);
  protected readonly error = signal('');
  protected readonly fieldErrors = signal<Record<string, string>>({});

  private readonly params = this.route.snapshot.queryParamMap;
  protected readonly info =
    this.params.get('verifie') === '1'
      ? 'Votre adresse e-mail est confirmée. Vous pouvez vous connecter.'
      : this.params.get('reinitialise') === '1'
        ? 'Mot de passe modifié. Connectez-vous avec le nouveau mot de passe.'
        : '';

  protected invalid(name: 'email' | 'password'): boolean {
    const control = this.form.controls[name];
    return (control.invalid && control.touched) || !!this.fieldErrors()[name];
  }

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.loading.set(true);
    this.error.set('');
    this.fieldErrors.set({});

    this.auth
      .login(this.form.getRawValue())
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (user) => {
          const fallback = user.is_admin ? '/admin' : '/mon-compte';
          void this.router.navigateByUrl(safeReturnUrl(this.params.get('retour'), fallback));
        },
        error: (err) => {
          const { message, fields } = extractApiError(err);
          this.error.set(fields['email'] ?? message);
          this.fieldErrors.set(fields);
        },
      });
  }
}
'@

Write-Fichier 'frontend/src/app/compte/inscription/inscription.html' @'
<section class="card">
  <h1>Créez votre compte<br /><span>IT Tools</span></h1>
  <p class="sub">Commandez, suivez vos livraisons et retrouvez vos favoris.</p>

  @if (error()) {
    <p class="alert error" role="alert">{{ error() }}</p>
  }

  <form [formGroup]="form" (ngSubmit)="submit()" novalidate>
    <div class="row">
      <label>
        Prénom
        <input type="text" formControlName="first_name" autocomplete="given-name" [class.invalid]="invalid('first_name')" />
        @if (serverError('first_name')) {
          <span class="field-error">{{ serverError('first_name') }}</span>
        } @else if (form.controls.first_name.touched && form.controls.first_name.invalid) {
          <span class="field-error">Le prénom est obligatoire.</span>
        }
      </label>
      <label>
        Nom
        <input type="text" formControlName="last_name" autocomplete="family-name" [class.invalid]="invalid('last_name')" />
        @if (serverError('last_name')) {
          <span class="field-error">{{ serverError('last_name') }}</span>
        } @else if (form.controls.last_name.touched && form.controls.last_name.invalid) {
          <span class="field-error">Le nom est obligatoire.</span>
        }
      </label>
    </div>

    <label>
      Adresse e-mail
      <input type="email" formControlName="email" autocomplete="email" [class.invalid]="invalid('email')" />
      @if (serverError('email')) {
        <span class="field-error">{{ serverError('email') }}</span>
      } @else if (form.controls.email.touched && form.controls.email.invalid) {
        <span class="field-error">Saisissez une adresse e-mail valide.</span>
      }
    </label>

    <label>
      Téléphone (facultatif)
      <input type="tel" formControlName="phone" autocomplete="tel" placeholder="+226 ..." [class.invalid]="invalid('phone')" />
      @if (serverError('phone')) {
        <span class="field-error">{{ serverError('phone') }}</span>
      }
    </label>

    <label>
      Mot de passe
      <input type="password" formControlName="password" autocomplete="new-password" [class.invalid]="invalid('password')" />
      @if (serverError('password')) {
        <span class="field-error">{{ serverError('password') }}</span>
      } @else if (form.controls.password.touched && form.controls.password.invalid) {
        <span class="field-error">8 caractères minimum, avec au moins une lettre et un chiffre.</span>
      }
    </label>

    <label>
      Confirmer le mot de passe
      <input
        type="password"
        formControlName="password_confirmation"
        autocomplete="new-password"
        [class.invalid]="invalid('password_confirmation') || (form.hasError('mismatch') && form.controls.password_confirmation.touched)"
      />
      @if (form.hasError('mismatch') && form.controls.password_confirmation.touched) {
        <span class="field-error">Les deux mots de passe ne correspondent pas.</span>
      }
    </label>

    <button type="submit" class="btn btn-primary" [disabled]="loading()">
      {{ loading() ? 'Création…' : 'Créer mon compte' }}
    </button>
  </form>

  <div class="links">
    <span>Déjà inscrit ?</span>
    <a routerLink="/connexion">Se connecter</a>
  </div>
</section>
'@

Write-Fichier 'frontend/src/app/compte/inscription/inscription.ts' @'
import { Component, inject, signal } from '@angular/core';
import {
  AbstractControl,
  NonNullableFormBuilder,
  ReactiveFormsModule,
  ValidationErrors,
  Validators,
} from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

/** Au moins 8 caractères, une lettre et un chiffre (même règle que Laravel). */
export const PASSWORD_PATTERN = /^(?=.*[A-Za-z])(?=.*\d).{8,}$/;

export function passwordsMatch(group: AbstractControl): ValidationErrors | null {
  const password = group.get('password')?.value;
  const confirmation = group.get('password_confirmation')?.value;
  return password && confirmation && password !== confirmation ? { mismatch: true } : null;
}

type Field = 'first_name' | 'last_name' | 'email' | 'phone' | 'password' | 'password_confirmation';

@Component({
  selector: 'app-inscription',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './inscription.html',
  styleUrl: '../auth-form.scss',
})
export class Inscription {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  protected readonly form = inject(NonNullableFormBuilder).group(
    {
      first_name: ['', [Validators.required, Validators.maxLength(80)]],
      last_name: ['', [Validators.required, Validators.maxLength(80)]],
      email: ['', [Validators.required, Validators.email]],
      phone: ['', [Validators.maxLength(30)]],
      password: ['', [Validators.required, Validators.pattern(PASSWORD_PATTERN)]],
      password_confirmation: ['', Validators.required],
    },
    { validators: passwordsMatch },
  );

  protected readonly loading = signal(false);
  protected readonly error = signal('');
  protected readonly fieldErrors = signal<Record<string, string>>({});

  protected invalid(name: Field): boolean {
    const control = this.form.controls[name];
    return (control.invalid && control.touched) || !!this.fieldErrors()[name];
  }

  protected serverError(name: Field): string {
    return this.fieldErrors()[name] ?? '';
  }

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.loading.set(true);
    this.error.set('');
    this.fieldErrors.set({});

    this.auth
      .register(this.form.getRawValue())
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: () => void this.router.navigate(['/mon-compte'], { queryParams: { bienvenue: 1 } }),
        error: (err) => {
          const { message, fields } = extractApiError(err);
          this.error.set(message);
          this.fieldErrors.set(fields);
        },
      });
  }
}
'@

Write-Fichier 'frontend/src/app/compte/mon-compte/mon-compte.html' @'
@if (auth.user(); as user) {
  <section class="card">
    <h1>Mon compte<br /><span>{{ user.full_name }}</span></h1>

    @if (welcome) {
      <p class="alert success">Bienvenue sur IT Tools ! Votre compte est créé.</p>
    }

    @if (!user.email_verified) {
      <p class="alert error">
        Confirmez votre adresse e-mail grâce au lien reçu à <strong>{{ user.email }}</strong>.
        La confirmation sera nécessaire pour passer commande.
      </p>
      <button type="button" class="btn btn-outline" (click)="resend()" [disabled]="sending()">
        {{ sending() ? 'Envoi…' : 'Renvoyer l’e-mail de confirmation' }}
      </button>
      @if (notice()) {
        <p class="sub">{{ notice() }}</p>
      }
    }

    <dl class="infos">
      <dt>E-mail</dt>
      <dd>{{ user.email }}</dd>
      <dt>Téléphone</dt>
      <dd>{{ user.phone || '—' }}</dd>
      <dt>Rôle</dt>
      <dd>{{ user.is_admin ? 'Administrateur' : 'Client' }}</dd>
    </dl>
    <p class="sub">Profil, adresses et commandes arrivent aux jours J5 et J6.</p>
  </section>
}
'@

Write-Fichier 'frontend/src/app/compte/mon-compte/mon-compte.ts' @'
import { Component, inject, signal } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-mon-compte',
  templateUrl: './mon-compte.html',
  styleUrl: '../auth-form.scss',
})
export class MonCompte {
  protected readonly auth = inject(AuthService);
  protected readonly welcome = inject(ActivatedRoute).snapshot.queryParamMap.get('bienvenue') === '1';

  protected readonly sending = signal(false);
  protected readonly notice = signal('');

  resend(): void {
    this.sending.set(true);
    this.auth.resendVerification().subscribe({
      next: (message) => {
        this.notice.set(message);
        this.sending.set(false);
      },
      error: (err) => {
        this.notice.set(extractApiError(err).message);
        this.sending.set(false);
      },
    });
  }
}
'@

Write-Fichier 'frontend/src/app/compte/mot-de-passe-oublie/mot-de-passe-oublie.html' @'
<section class="card">
  <h1>Mot de passe<br /><span>oublié ?</span></h1>
  <p class="sub">Indiquez votre adresse e-mail : nous vous enverrons un lien pour en choisir un nouveau.</p>

  @if (success()) {
    <p class="alert success">{{ success() }}</p>
  } @else {
    @if (error()) {
      <p class="alert error" role="alert">{{ error() }}</p>
    }
    <form [formGroup]="form" (ngSubmit)="submit()" novalidate>
      <label>
        Adresse e-mail
        <input
          type="email"
          formControlName="email"
          autocomplete="email"
          [class.invalid]="form.controls.email.touched && form.controls.email.invalid"
        />
        @if (form.controls.email.touched && form.controls.email.invalid) {
          <span class="field-error">Saisissez une adresse e-mail valide.</span>
        }
      </label>
      <button type="submit" class="btn btn-primary" [disabled]="loading()">
        {{ loading() ? 'Envoi…' : 'Recevoir le lien' }}
      </button>
    </form>
  }

  <div class="links">
    <a routerLink="/connexion">Retour à la connexion</a>
  </div>
</section>
'@

Write-Fichier 'frontend/src/app/compte/mot-de-passe-oublie/mot-de-passe-oublie.ts' @'
import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';

@Component({
  selector: 'app-mot-de-passe-oublie',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './mot-de-passe-oublie.html',
  styleUrl: '../auth-form.scss',
})
export class MotDePasseOublie {
  private readonly auth = inject(AuthService);

  protected readonly form = inject(NonNullableFormBuilder).group({
    email: ['', [Validators.required, Validators.email]],
  });

  protected readonly loading = signal(false);
  protected readonly error = signal('');
  protected readonly success = signal('');

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.loading.set(true);
    this.error.set('');

    this.auth
      .forgotPassword(this.form.getRawValue().email)
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (message) => this.success.set(message),
        error: (err) => this.error.set(extractApiError(err).message),
      });
  }
}
'@

Write-Fichier 'frontend/src/app/compte/reinitialiser-mot-de-passe/reinitialiser-mot-de-passe.html' @'
<section class="card">
  <h1>Nouveau<br /><span>mot de passe</span></h1>

  @if (!token || !email) {
    <p class="alert error">Lien invalide ou incomplet. Demandez un nouveau lien.</p>
    <div class="links">
      <a routerLink="/mot-de-passe-oublie">Demander un nouveau lien</a>
    </div>
  } @else {
    <p class="sub">Compte : <strong>{{ email }}</strong></p>

    @if (error()) {
      <p class="alert error" role="alert">{{ error() }}</p>
    }

    <form [formGroup]="form" (ngSubmit)="submit()" novalidate>
      <label>
        Nouveau mot de passe
        <input
          type="password"
          formControlName="password"
          autocomplete="new-password"
          [class.invalid]="form.controls.password.touched && form.controls.password.invalid"
        />
        @if (form.controls.password.touched && form.controls.password.invalid) {
          <span class="field-error">8 caractères minimum, avec au moins une lettre et un chiffre.</span>
        }
      </label>
      <label>
        Confirmer le mot de passe
        <input type="password" formControlName="password_confirmation" autocomplete="new-password" />
        @if (form.hasError('mismatch') && form.controls.password_confirmation.touched) {
          <span class="field-error">Les deux mots de passe ne correspondent pas.</span>
        }
      </label>
      <button type="submit" class="btn btn-primary" [disabled]="loading()">
        {{ loading() ? 'Enregistrement…' : 'Enregistrer' }}
      </button>
    </form>
  }
</section>
'@

Write-Fichier 'frontend/src/app/compte/reinitialiser-mot-de-passe/reinitialiser-mot-de-passe.ts' @'
import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../core/services/auth.service';
import { extractApiError } from '../../shared/utils/api-error';
import { PASSWORD_PATTERN, passwordsMatch } from '../inscription/inscription';

@Component({
  selector: 'app-reinitialiser-mot-de-passe',
  imports: [ReactiveFormsModule, RouterLink],
  templateUrl: './reinitialiser-mot-de-passe.html',
  styleUrl: '../auth-form.scss',
})
export class ReinitialiserMotDePasse {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly params = inject(ActivatedRoute).snapshot.queryParamMap;

  protected readonly token = this.params.get('token') ?? '';
  protected readonly email = this.params.get('email') ?? '';

  protected readonly form = inject(NonNullableFormBuilder).group(
    {
      password: ['', [Validators.required, Validators.pattern(PASSWORD_PATTERN)]],
      password_confirmation: ['', Validators.required],
    },
    { validators: passwordsMatch },
  );

  protected readonly loading = signal(false);
  protected readonly error = signal('');

  submit(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }
    this.loading.set(true);
    this.error.set('');

    this.auth
      .resetPassword({ token: this.token, email: this.email, ...this.form.getRawValue() })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: () => void this.router.navigate(['/connexion'], { queryParams: { reinitialise: 1 } }),
        error: (err) => {
          const { message, fields } = extractApiError(err);
          this.error.set(fields['password'] ?? fields['email'] ?? message);
        },
      });
  }
}
'@

Write-Fichier 'frontend/src/app/core/guards/auth.guards.spec.ts' @'
import { TestBed } from '@angular/core/testing';
import { ActivatedRouteSnapshot, Route, Router, RouterStateSnapshot, UrlTree } from '@angular/router';
import { provideRouter } from '@angular/router';
import { Observable, firstValueFrom, of } from 'rxjs';
import { adminGuard, authGuard, guestGuard } from './auth.guards';
import { AuthService } from '../services/auth.service';
import { User } from '../models/user';

function fakeUser(isAdmin: boolean): User {
  return {
    id: 1,
    first_name: 'Test',
    last_name: 'User',
    full_name: 'Test User',
    email: 't@ittools.test',
    phone: null,
    role: isAdmin ? 'admin' : 'client',
    is_admin: isAdmin,
    email_verified: true,
    personalization_consent: false,
    created_at: '',
  };
}

function setup(user: User | null) {
  TestBed.configureTestingModule({
    providers: [provideRouter([]), { provide: AuthService, useValue: { ensureLoaded: () => of(user) } }],
  });
  return TestBed.inject(Router);
}

const route = {} as ActivatedRouteSnapshot;
const state = { url: '/mon-compte' } as RouterStateSnapshot;

async function run(result: unknown): Promise<boolean | UrlTree> {
  return firstValueFrom(result as Observable<boolean | UrlTree>);
}

describe('Guards', () => {
  it('authGuard redirige un visiteur vers /connexion avec retour', async () => {
    const router = setup(null);
    const res = await run(TestBed.runInInjectionContext(() => authGuard(route, state)));
    expect(router.serializeUrl(res as UrlTree)).toBe('/connexion?retour=%2Fmon-compte');
  });

  it('authGuard laisse passer un utilisateur connecté', async () => {
    setup(fakeUser(false));
    expect(await run(TestBed.runInInjectionContext(() => authGuard(route, state)))).toBe(true);
  });

  it('guestGuard renvoie un client connecté vers /mon-compte', async () => {
    const router = setup(fakeUser(false));
    const res = await run(TestBed.runInInjectionContext(() => guestGuard(route, state)));
    expect(router.serializeUrl(res as UrlTree)).toBe('/mon-compte');
  });

  it("adminGuard refuse l'espace admin à un client", async () => {
    const router = setup(fakeUser(false));
    const res = await run(TestBed.runInInjectionContext(() => adminGuard({} as Route, [], {} as never)));
    expect(router.serializeUrl(res as UrlTree)).toBe('/');
  });

  it("adminGuard autorise un administrateur", async () => {
    setup(fakeUser(true));
    expect(await run(TestBed.runInInjectionContext(() => adminGuard({} as Route, [], {} as never)))).toBe(true);
  });
});
'@

Write-Fichier 'frontend/src/app/core/guards/auth.guards.ts' @'
import { inject } from '@angular/core';
import { CanActivateFn, CanMatchFn, Router } from '@angular/router';
import { map } from 'rxjs/operators';
import { AuthService } from '../services/auth.service';

/** Page réservée aux utilisateurs connectés. */
export const authGuard: CanActivateFn = (_route, state) => {
  const router = inject(Router);
  return inject(AuthService)
    .ensureLoaded()
    .pipe(
      map((user) =>
        user ? true : router.createUrlTree(['/connexion'], { queryParams: { retour: state.url } }),
      ),
    );
};

/** Page réservée aux visiteurs non connectés (connexion, inscription...). */
export const guestGuard: CanActivateFn = () => {
  const router = inject(Router);
  return inject(AuthService)
    .ensureLoaded()
    .pipe(map((user) => (user ? router.createUrlTree([user.is_admin ? '/admin' : '/mon-compte']) : true)));
};

/** Espace admin : le module n'est même pas chargé pour un client (la vraie protection reste côté serveur). */
export const adminGuard: CanMatchFn = () => {
  const router = inject(Router);
  return inject(AuthService)
    .ensureLoaded()
    .pipe(
      map((user) => {
        if (user?.is_admin) {
          return true;
        }
        return router.createUrlTree(user ? ['/'] : ['/connexion'], user ? {} : { queryParams: { retour: '/admin' } });
      }),
    );
};
'@

Write-Fichier 'frontend/src/app/core/interceptors/auth.interceptor.ts' @'
import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, throwError } from 'rxjs';
import { AuthService } from '../services/auth.service';

/** Session expirée (401) : on oublie l'utilisateur et on renvoie vers la connexion. */
export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const auth = inject(AuthService);
  const router = inject(Router);

  return next(req).pipe(
    catchError((err: unknown) => {
      const isSessionCheck = req.url.endsWith('/auth/me') || req.url.endsWith('/auth/logout');
      if (err instanceof HttpErrorResponse && err.status === 401 && !isSessionCheck) {
        auth.clear();
        void router.navigate(['/connexion'], { queryParams: { retour: router.url } });
      }
      return throwError(() => err);
    }),
  );
};
'@

Write-Fichier 'frontend/src/app/core/models/api.ts' @'
/** Format de réponse unique de l'API Laravel. */
export interface ApiResponse<T> {
  data: T;
  message: string | null;
  errors: Record<string, string[]> | null;
}
'@

Write-Fichier 'frontend/src/app/core/models/user.ts' @'
export type UserRole = 'client' | 'admin';

export interface User {
  id: number;
  first_name: string;
  last_name: string;
  full_name: string;
  email: string;
  phone: string | null;
  role: UserRole;
  is_admin: boolean;
  email_verified: boolean;
  personalization_consent: boolean;
  created_at: string;
}

export interface LoginPayload {
  email: string;
  password: string;
  remember: boolean;
}

export interface RegisterPayload {
  first_name: string;
  last_name: string;
  email: string;
  phone: string;
  password: string;
  password_confirmation: string;
}

export interface ResetPasswordPayload {
  token: string;
  email: string;
  password: string;
  password_confirmation: string;
}
'@

Write-Fichier 'frontend/src/app/core/services/auth.service.spec.ts' @'
import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { AuthService } from './auth.service';
import { User } from '../models/user';

const client: User = {
  id: 2,
  first_name: 'Awa',
  last_name: 'Ouédraogo',
  full_name: 'Awa Ouédraogo',
  email: 'client@ittools.test',
  phone: null,
  role: 'client',
  is_admin: false,
  email_verified: true,
  personalization_consent: false,
  created_at: '2026-12-11T10:00:00Z',
};

describe('AuthService', () => {
  let service: AuthService;
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [provideHttpClient(), provideHttpClientTesting()],
    });
    service = TestBed.inject(AuthService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  it('demande le cookie CSRF puis se connecte', () => {
    let result: User | undefined;
    service.login({ email: client.email, password: 'Client@12345', remember: false }).subscribe((u) => (result = u));

    http.expectOne('/sanctum/csrf-cookie').flush(null);
    const req = http.expectOne('/api/v1/auth/login');
    expect(req.request.method).toBe('POST');
    req.flush({ data: client, message: 'ok', errors: null });

    expect(result?.email).toBe(client.email);
    expect(service.isLoggedIn()).toBe(true);
    expect(service.isAdmin()).toBe(false);
  });

  it("ensureLoaded n'appelle /me qu'une seule fois", () => {
    service.ensureLoaded().subscribe();
    service.ensureLoaded().subscribe();
    http.expectOne('/api/v1/auth/me').flush({ data: client, message: null, errors: null });

    service.ensureLoaded().subscribe();
    http.expectNone('/api/v1/auth/me');
    expect(service.user()?.id).toBe(2);
  });

  it('considère le visiteur comme non connecté si /me renvoie 401', () => {
    let result: User | null | undefined;
    service.ensureLoaded().subscribe((u) => (result = u));
    http.expectOne('/api/v1/auth/me').flush({ message: 'Non authentifié.' }, { status: 401, statusText: 'Unauthorized' });

    expect(result).toBeNull();
    expect(service.isLoggedIn()).toBe(false);
  });

  it("oublie l'utilisateur après la déconnexion", () => {
    service.login({ email: client.email, password: 'x', remember: false }).subscribe();
    http.expectOne('/sanctum/csrf-cookie').flush(null);
    http.expectOne('/api/v1/auth/login').flush({ data: client, message: null, errors: null });

    service.logout().subscribe();
    http.expectOne('/api/v1/auth/logout').flush({ data: null, message: 'ok', errors: null });
    expect(service.user()).toBeNull();
  });
});
'@

Write-Fichier 'frontend/src/app/core/services/auth.service.ts' @'
import { computed, inject, Injectable, signal } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable, of } from 'rxjs';
import { catchError, finalize, map, shareReplay, switchMap, tap } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiResponse } from '../models/api';
import { LoginPayload, RegisterPayload, ResetPasswordPayload, User } from '../models/user';

/**
 * Authentification SPA par cookie (Laravel Sanctum).
 * 1. GET /sanctum/csrf-cookie  -> cookie XSRF-TOKEN
 * 2. POST /api/v1/auth/login   -> cookie de session
 * Angular renvoie automatiquement l'en-tête X-XSRF-TOKEN sur les POST/PUT/DELETE.
 */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly http = inject(HttpClient);
  private readonly api = `${environment.apiUrl}/auth`;

  private readonly currentUser = signal<User | null>(null);
  private loaded = false;
  private loading$: Observable<User | null> | null = null;

  readonly user = this.currentUser.asReadonly();
  readonly isLoggedIn = computed(() => this.currentUser() !== null);
  readonly isAdmin = computed(() => this.currentUser()?.is_admin === true);

  /** Charge l'utilisateur connecté une seule fois (démarrage de l'app, guards). */
  ensureLoaded(): Observable<User | null> {
    if (this.loaded) {
      return of(this.currentUser());
    }
    this.loading$ ??= this.http.get<ApiResponse<User>>(`${this.api}/me`).pipe(
      map((res) => res.data),
      catchError(() => of(null)),
      tap((user) => this.setUser(user)),
      finalize(() => (this.loading$ = null)),
      shareReplay(1),
    );
    return this.loading$;
  }

  register(payload: RegisterPayload): Observable<User> {
    return this.withCsrf(() => this.http.post<ApiResponse<User>>(`${this.api}/register`, payload)).pipe(
      map((res) => res.data),
      tap((user) => this.setUser(user)),
    );
  }

  login(payload: LoginPayload): Observable<User> {
    return this.withCsrf(() => this.http.post<ApiResponse<User>>(`${this.api}/login`, payload)).pipe(
      map((res) => res.data),
      tap((user) => this.setUser(user)),
    );
  }

  logout(): Observable<void> {
    return this.http.post<ApiResponse<null>>(`${this.api}/logout`, {}).pipe(
      map(() => undefined),
      finalize(() => this.clear()),
    );
  }

  forgotPassword(email: string): Observable<string> {
    return this.withCsrf(() =>
      this.http.post<ApiResponse<null>>(`${this.api}/forgot-password`, { email }),
    ).pipe(map((res) => res.message ?? ''));
  }

  resetPassword(payload: ResetPasswordPayload): Observable<string> {
    return this.withCsrf(() =>
      this.http.post<ApiResponse<null>>(`${this.api}/reset-password`, payload),
    ).pipe(map((res) => res.message ?? ''));
  }

  resendVerification(): Observable<string> {
    return this.http
      .post<ApiResponse<null>>(`${this.api}/email/verification-notification`, {})
      .pipe(map((res) => res.message ?? ''));
  }

  /** Oublie l'utilisateur côté front (après déconnexion ou réponse 401). */
  clear(): void {
    this.setUser(null);
  }

  private setUser(user: User | null): void {
    this.currentUser.set(user);
    this.loaded = true;
  }

  private withCsrf<T>(request: () => Observable<T>): Observable<T> {
    return this.http.get<void>('/sanctum/csrf-cookie').pipe(switchMap(request));
  }
}
'@

Write-Fichier 'frontend/src/app/shared/header/header.html' @'
<header class="header">
  <a routerLink="/" class="logo">
    <span class="logo-mark">IT</span>
    <span class="logo-text">IT Tools</span>
  </a>

  <nav class="nav">
    @if (auth.user(); as user) {
      @if (user.is_admin) {
        <a routerLink="/admin" routerLinkActive="active">Administration</a>
      }
      <a routerLink="/mon-compte" routerLinkActive="active">Bonjour, {{ user.first_name }}</a>
      <button type="button" class="link" (click)="logout()">Déconnexion</button>
    } @else {
      <a routerLink="/connexion" routerLinkActive="active">Connexion</a>
      <a routerLink="/inscription" class="btn btn-primary btn-sm">Créer un compte</a>
    }
  </nav>
</header>
'@

Write-Fichier 'frontend/src/app/shared/header/header.scss' @'
.header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 16px clamp(16px, 4vw, 48px);
  border-bottom: 1px solid var(--itt-border);
}

.logo {
  display: flex;
  align-items: center;
  gap: 10px;
  font-weight: 800;
  font-size: 1.25rem;
}

.logo-mark {
  display: grid;
  place-items: center;
  width: 38px;
  height: 38px;
  border-radius: 50%;
  background: var(--itt-green);
  color: var(--itt-white);
  font-size: 0.85rem;
}

.nav {
  display: flex;
  align-items: center;
  gap: 20px;
  font-weight: 600;

  a.active {
    color: var(--itt-green);
  }
}

.link {
  background: none;
  border: none;
  padding: 0;
  font-weight: 600;
  color: var(--itt-muted);

  &:hover {
    color: var(--itt-green);
  }
}

.btn-sm {
  padding: 8px 18px;
}

@media (max-width: 600px) {
  .logo-text {
    display: none;
  }

  .nav {
    gap: 12px;
    font-size: 0.9rem;
  }
}
'@

Write-Fichier 'frontend/src/app/shared/header/header.ts' @'
import { Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';

@Component({
  selector: 'app-header',
  imports: [RouterLink, RouterLinkActive],
  templateUrl: './header.html',
  styleUrl: './header.scss',
})
export class Header {
  protected readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  logout(): void {
    this.auth.logout().subscribe({
      complete: () => void this.router.navigate(['/']),
      error: () => void this.router.navigate(['/']),
    });
  }
}
'@

Write-Fichier 'frontend/src/app/shared/utils/api-error.spec.ts' @'
import { HttpErrorResponse } from '@angular/common/http';
import { extractApiError, safeReturnUrl } from './api-error';

describe('extractApiError', () => {
  it('récupère le message et la première erreur de chaque champ', () => {
    const err = new HttpErrorResponse({
      status: 422,
      error: { data: null, message: 'Données invalides.', errors: { email: ['Déjà utilisé.', 'autre'] } },
    });
    expect(extractApiError(err)).toEqual({ message: 'Données invalides.', fields: { email: 'Déjà utilisé.' } });
  });

  it('donne un message clair quand le serveur est injoignable', () => {
    expect(extractApiError(new HttpErrorResponse({ status: 0 })).message).toContain('injoignable');
  });
});

describe('safeReturnUrl', () => {
  it('accepte un chemin interne', () => expect(safeReturnUrl('/mon-compte', '/')).toBe('/mon-compte'));
  it('refuse une URL externe', () => expect(safeReturnUrl('//evil.com', '/')).toBe('/'));
  it('refuse une URL absolue', () => expect(safeReturnUrl('https://evil.com', '/')).toBe('/'));
});
'@

Write-Fichier 'frontend/src/app/shared/utils/api-error.ts' @'
import { HttpErrorResponse } from '@angular/common/http';
import { ApiResponse } from '../../core/models/api';

export interface ApiError {
  message: string;
  fields: Record<string, string>;
}

/** Transforme une erreur HTTP Laravel en message global + premier message par champ. */
export function extractApiError(err: unknown): ApiError {
  if (!(err instanceof HttpErrorResponse)) {
    return { message: 'Une erreur est survenue.', fields: {} };
  }

  const body = (err.error ?? null) as Partial<ApiResponse<unknown>> | null;
  const fields: Record<string, string> = {};
  for (const [key, value] of Object.entries(body?.errors ?? {})) {
    fields[key] = Array.isArray(value) ? value[0] : String(value);
  }

  let message = body?.message ?? '';
  if (!message) {
    message =
      err.status === 0
        ? 'Serveur injoignable. Réessayez dans un instant.'
        : err.status === 419
          ? 'Votre session a expiré. Rechargez la page.'
          : 'Une erreur est survenue.';
  }
  return { message, fields };
}

/** N'accepte que les chemins internes (anti redirection ouverte). */
export function safeReturnUrl(url: string | null, fallback: string): string {
  return url && /^\/(?!\/)/.test(url) ? url : fallback;
}
'@

# Ancien composant racine remplace par un template inline
foreach ($f in @('frontend\src\app\app.html', 'frontend\src\app\app.scss')) {
    $p = Join-Path $Root $f
    if (Test-Path $p) { Remove-Item $p -Force; Info "supprime : $f" }
}

# =====================================================================
Titre "Rechargement des services"
# =====================================================================
docker compose up -d
Check "docker compose up"
docker compose exec -T backend php artisan optimize:clear
docker compose restart queue reverb scheduler
Info "Worker de file d'attente redemarre (nouvelles notifications e-mail)."

# =====================================================================
Titre "Tests back-end (Laravel)"
# =====================================================================
docker compose exec -T backend php artisan test
$testsBack = ($LASTEXITCODE -eq 0)

# =====================================================================
Titre "Tests et build front-end (Angular)"
# =====================================================================
Set-Location (Join-Path $Root 'frontend')
$env:NG_CLI_ANALYTICS = 'false'
npx ng test --watch=false
$testsFront = ($LASTEXITCODE -eq 0)
npx ng build
$buildFront = ($LASTEXITCODE -eq 0)
Set-Location $Root

# =====================================================================
Titre "Commit"
# =====================================================================
git add -A
git commit -q -m "feat: authentification (inscription, connexion, verification e-mail, mot de passe oublie, roles) (J2)"
Info "Commit cree sur feature/authentification"

if ($testsBack -and $testsFront -and $buildFront) {
    git checkout -q develop
    git merge -q --no-ff feature/authentification -m "Merge feature/authentification dans develop"
    Info "Fusionne dans develop (tous les tests passent)."
} else {
    Alerte "Tests back : $testsBack | Tests front : $testsFront | Build front : $buildFront"
    Alerte "La branche n'est PAS fusionnee dans develop. Envoyez les erreurs ci-dessus."
}

Write-Host ""
Write-Host "  J2 termine. A tester dans le navigateur :" -ForegroundColor Green
Write-Host "  Inscription : http://localhost:4200/inscription" -ForegroundColor Green
Write-Host "  Connexion   : http://localhost:4200/connexion" -ForegroundColor Green
Write-Host "  E-mails     : http://localhost:8025 (lien de confirmation, mot de passe oublie)" -ForegroundColor Green
Write-Host "  Admin       : admin@ittools.test / Admin@12345 -> http://localhost:4200/admin" -ForegroundColor Green
Write-Host "  Client      : client@ittools.test / Client@12345 (l'admin doit lui etre refuse)" -ForegroundColor Green
