# =====================================================================
#  IT Tools - J8 - Script 14 : espace admin complet [back-end]
#  - Tableau de bord : ventes jour/mois, commandes en attente, ruptures,
#    graphique 30 jours, top 5 produits, dernieres commandes, paiements echoues
#  - Commandes : liste filtrable, detail, changement de statut (+ e-mails)
#  - Clients : liste, fiche, blocage/deblocage
#  - Paiements : liste
#  Prerequis : J1 a J7 dans develop.
#  Lancement :  ittrun 14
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

Titre "Verifications"
if (-not (Test-Path (Join-Path $Root 'backend\artisan'))) { throw "Projet introuvable dans $Root (-Root)." }
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker ne repond pas : ouvrez Docker Desktop (les tests back-end en ont besoin)." }
Set-Location $Root
Info "Projet : $Root"

Titre "Branche feature/admin"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J8" }
git checkout -q develop; Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/admin
if ($LASTEXITCODE -eq 0) { git checkout -q feature/admin } else { git checkout -q -b feature/admin }
Check "branche"
Info "Branche : $(git branch --show-current)"

# =====================================================================
Titre "Fichiers back-end"
# =====================================================================
Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminCustomerController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\OrderStatus;
use App\Enums\UserRole;
use App\Http\Controllers\Controller;
use App\Models\User;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminCustomerController extends Controller
{
    private const PAID = [OrderStatus::Payee->value, OrderStatus::Expediee->value, OrderStatus::Livree->value];

    public function index(Request $request): JsonResponse
    {
        $query = User::query()->where('role', UserRole::Client->value);

        if ($search = trim((string) $request->query('q', ''))) {
            $query->where(fn (Builder $q) => $q->where('first_name', 'like', "%{$search}%")
                ->orWhere('last_name', 'like', "%{$search}%")
                ->orWhere('email', 'like', "%{$search}%"));
        }
        if ($request->query('blocked') === '1') {
            $query->where('is_blocked', true);
        }

        $page = $query->withCount('orders')->latest()->paginate(15)->withQueryString();

        return ApiResponse::success([
            'items' => $page->through(fn (User $u) => [
                'id' => $u->id,
                'full_name' => $u->fullName(),
                'email' => $u->email,
                'phone' => $u->phone,
                'orders_count' => $u->orders_count,
                'is_blocked' => $u->is_blocked,
                'email_verified' => $u->email_verified_at !== null,
                'created_at' => $u->created_at?->toIso8601String(),
            ])->items(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(User $customer): JsonResponse
    {
        abort_if($customer->isAdmin(), 404, 'Client introuvable.');

        $orders = $customer->orders()->latest()->limit(20)->get();
        $totalSpent = (int) $customer->orders()->whereIn('status', self::PAID)->sum('total');

        return ApiResponse::success([
            'id' => $customer->id,
            'full_name' => $customer->fullName(),
            'email' => $customer->email,
            'phone' => $customer->phone,
            'is_blocked' => $customer->is_blocked,
            'total_spent' => $totalSpent,
            'orders' => $orders->map(fn ($o) => [
                'id' => $o->id,
                'reference' => $o->reference,
                'total' => $o->total,
                'status' => $o->status->value,
                'status_label' => $o->status->label(),
                'created_at' => $o->created_at?->toIso8601String(),
            ]),
        ]);
    }

    public function toggleBlock(Request $request, User $customer): JsonResponse
    {
        abort_if($customer->isAdmin(), 422, 'Impossible de bloquer un administrateur.');

        $customer->update(['is_blocked' => ! $customer->is_blocked]);
        AdminLogger::log($request->user(), $customer->is_blocked ? 'customer.blocked' : 'customer.unblocked', $customer);

        return ApiResponse::success(
            ['id' => $customer->id, 'is_blocked' => $customer->is_blocked],
            $customer->is_blocked ? 'Compte bloqué.' : 'Compte débloqué.'
        );
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminDashboardController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\OrderStatus;
use App\Enums\PaymentStatus;
use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;

class AdminDashboardController extends Controller
{
    private const PAID = [
        OrderStatus::Payee->value,
        OrderStatus::Expediee->value,
        OrderStatus::Livree->value,
    ];

    public function index(): JsonResponse
    {
        // Recalcul au plus une fois par minute (cahier 15.4)
        $data = Cache::remember('admin.dashboard', 60, fn () => [
            'today_sales' => $this->salesBetween(today(), now()),
            'month_sales' => $this->salesBetween(now()->startOfMonth(), now()),
            'pending_orders' => Order::where('status', OrderStatus::EnAttente->value)->count(),
            'out_of_stock' => Product::where('is_active', true)->where('stock', 0)->count(),
            'low_stock' => Product::where('is_active', true)->whereColumn('stock', '<=', 'low_stock_threshold')->where('stock', '>', 0)->count(),
            'failed_payments' => Payment::where('status', PaymentStatus::Declined->value)->count(),
            'sales_chart' => $this->salesChart(),
            'top_products' => $this->topProducts(),
            'recent_orders' => $this->recentOrders(),
        ]);

        return ApiResponse::success($data);
    }

    private function salesBetween(Carbon $from, Carbon $to): int
    {
        return (int) Order::whereIn('status', self::PAID)
            ->whereBetween('paid_at', [$from, $to])
            ->sum('total');
    }

    /** Totaux des ventes payées, jour par jour, sur 30 jours. */
    private function salesChart(): array
    {
        $start = today()->subDays(29);
        $orders = Order::whereIn('status', self::PAID)
            ->where('paid_at', '>=', $start)
            ->get(['total', 'paid_at']);

        $byDay = [];
        for ($i = 0; $i < 30; $i++) {
            $byDay[$start->copy()->addDays($i)->toDateString()] = 0;
        }
        foreach ($orders as $order) {
            $day = $order->paid_at?->toDateString();
            if ($day !== null && isset($byDay[$day])) {
                $byDay[$day] += $order->total;
            }
        }

        return collect($byDay)->map(fn ($total, $date) => ['date' => $date, 'total' => $total])->values()->all();
    }

    /** Top 5 des produits par quantité vendue (commandes payées). */
    private function topProducts(): array
    {
        return OrderItem::query()
            ->selectRaw('product_id, product_name, SUM(quantity) as qty')
            ->whereHas('order', fn ($q) => $q->whereIn('status', self::PAID))
            ->groupBy('product_id', 'product_name')
            ->orderByDesc('qty')
            ->limit(5)
            ->get()
            ->map(fn ($row) => ['product_id' => $row->product_id, 'name' => $row->product_name, 'quantity' => (int) $row->qty])
            ->all();
    }

    private function recentOrders(): array
    {
        return Order::with('user:id,first_name,last_name')
            ->latest()
            ->limit(8)
            ->get()
            ->map(fn (Order $o) => [
                'id' => $o->id,
                'reference' => $o->reference,
                'client' => $o->user?->fullName(),
                'total' => $o->total,
                'status' => $o->status->value,
                'status_label' => $o->status->label(),
                'created_at' => $o->created_at?->toIso8601String(),
            ])->all();
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminOrderController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\OrderStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\UpdateOrderStatusRequest;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Services\Order\OrderStatusService;
use App\Support\ApiResponse;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use RuntimeException;

class AdminOrderController extends Controller
{
    public function __construct(private readonly OrderStatusService $statusService) {}

    public function index(Request $request): JsonResponse
    {
        $query = Order::query()->with('user:id,first_name,last_name');

        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        if ($search = trim((string) $request->query('q', ''))) {
            $query->where(function (Builder $q) use ($search) {
                $q->where('reference', 'like', "%{$search}%")
                    ->orWhereHas('user', fn (Builder $u) => $u->where('first_name', 'like', "%{$search}%")
                        ->orWhere('last_name', 'like', "%{$search}%")
                        ->orWhere('email', 'like', "%{$search}%"));
            });
        }
        if ($from = $request->query('from')) {
            $query->whereDate('created_at', '>=', $from);
        }
        if ($to = $request->query('to')) {
            $query->whereDate('created_at', '<=', $to);
        }

        $page = $query->latest()->paginate(15)->withQueryString();

        return ApiResponse::success([
            'items' => $page->through(fn (Order $o) => [
                'id' => $o->id,
                'reference' => $o->reference,
                'client' => $o->user?->fullName(),
                'total' => $o->total,
                'status' => $o->status->value,
                'status_label' => $o->status->label(),
                'created_at' => $o->created_at?->toIso8601String(),
            ])->items(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Order $order): JsonResponse
    {
        return ApiResponse::success(new OrderResource($order->load(['items', 'payment', 'user'])));
    }

    public function updateStatus(UpdateOrderStatusRequest $request, Order $order): JsonResponse
    {
        try {
            $order = $this->statusService->change(
                $order->load('items'),
                OrderStatus::from($request->validated()['status']),
                $request->user(),
                $request->input('reason'),
            );
        } catch (RuntimeException $e) {
            return ApiResponse::error($e->getMessage(), null, 422);
        }

        return ApiResponse::success(new OrderResource($order->load(['items', 'payment'])), 'Statut mis à jour.');
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminPaymentController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminPaymentController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Payment::query()->with('order:id,reference,user_id', 'order.user:id,first_name,last_name');

        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }

        $page = $query->latest()->paginate(15)->withQueryString();

        return ApiResponse::success([
            'items' => $page->through(fn (Payment $p) => [
                'id' => $p->id,
                'reference' => $p->order?->reference,
                'client' => $p->order?->user?->fullName(),
                'method' => $p->method?->value,
                'amount' => $p->amount,
                'status' => $p->status->value,
                'transaction_id' => $p->fedapay_transaction_id,
                'paid_at' => $p->paid_at?->toIso8601String(),
                'created_at' => $p->created_at?->toIso8601String(),
            ])->items(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Admin/UpdateOrderStatusRequest.php' @'
<?php

namespace App\Http\Requests\Admin;

use App\Enums\OrderStatus;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateOrderStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'status' => ['required', Rule::in([
                OrderStatus::Expediee->value,
                OrderStatus::Livree->value,
                OrderStatus::Annulee->value,
            ])],
            'reason' => ['nullable', 'string', 'max:255'],
        ];
    }
}
'@

Write-Fichier 'backend/app/Notifications/OrderStatusNotification.php' @'
<?php

namespace App\Notifications;

use App\Enums\OrderStatus;
use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/** E-mails de suivi : expédiée, livrée, annulée (cahier des charges, section 7). */
class OrderStatusNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(public readonly Order $order, public readonly OrderStatus $status) {}

    public function via($notifiable): array
    {
        return ['mail'];
    }

    public function toMail($notifiable): MailMessage
    {
        $ref = $this->order->reference;
        $suivi = rtrim((string) config('ittools.frontend_url'), '/').'/mon-compte?onglet=commandes';

        $mail = (new MailMessage)->greeting('Bonjour '.$notifiable->first_name.',');

        return match ($this->status) {
            OrderStatus::Expediee => $mail
                ->subject("Votre commande {$ref} est expédiée")
                ->line("Bonne nouvelle : votre commande {$ref} vient d'être expédiée.")
                ->action('Suivre ma commande', $suivi),
            OrderStatus::Livree => $mail
                ->subject("Votre commande {$ref} est livrée")
                ->line("Votre commande {$ref} a été livrée. Merci de votre confiance !")
                ->action('Voir ma commande', $suivi),
            OrderStatus::Annulee => $mail
                ->subject("Votre commande {$ref} a été annulée")
                ->line("Votre commande {$ref} a été annulée.")
                ->line($this->order->cancel_reason ? 'Motif : '.$this->order->cancel_reason : '')
                ->action('Voir mes commandes', $suivi),
            default => $mail->subject("Mise à jour de votre commande {$ref}")
                ->line('Le statut de votre commande a changé.'),
        };
    }
}
'@

Write-Fichier 'backend/app/Services/Order/OrderStatusService.php' @'
<?php

namespace App\Services\Order;

use App\Enums\OrderStatus;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Notifications\OrderStatusNotification;
use App\Support\AdminLogger;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/** Changement de statut d'une commande par l'admin (transitions + e-mails + stock). */
class OrderStatusService
{
    /**
     * @throws RuntimeException si la transition n'est pas autorisée
     */
    public function change(Order $order, OrderStatus $target, ?User $admin, ?string $reason = null): Order
    {
        if (! $order->status->canTransitionTo($target)) {
            throw new RuntimeException("Passage de « {$order->status->label()} » à « {$target->label()} » non autorisé.");
        }

        DB::transaction(function () use ($order, $target, $reason) {
            $extra = match ($target) {
                OrderStatus::Expediee => ['shipped_at' => now()],
                OrderStatus::Livree => ['delivered_at' => now()],
                OrderStatus::Annulee => ['cancelled_at' => now(), 'cancel_reason' => $reason],
                default => [],
            };

            if (! $order->transitionTo($target, $extra)) {
                throw new RuntimeException('La commande a changé entre-temps, réessayez.');
            }

            // Annulation : on remet les quantités en stock
            if ($target === OrderStatus::Annulee) {
                foreach ($order->items as $item) {
                    Product::whereKey($item->product_id)->increment('stock', $item->quantity);
                }
            }
        });

        AdminLogger::log($admin, 'order.status_changed', $order, ['status' => $target->value]);
        $order->user->notify(new OrderStatusNotification($order->refresh(), $target));

        return $order;
    }
}
'@

Write-Fichier 'backend/routes/api.php' @'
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
use App\Http\Controllers\Api\V1\ChatController;
use App\Http\Controllers\Api\V1\FavoriteController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\ProductController;
use App\Http\Controllers\Api\V1\PaymentController;
use App\Http\Controllers\Api\V1\ProfileController;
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
            ->middleware(['signed', 'throttle:6,1'])
            ->name('verification.verify');

        Route::middleware(['auth:sanctum', 'not.blocked'])->group(function () {
            Route::get('/me', [AuthController::class, 'me']);
            Route::post('/logout', [AuthController::class, 'logout']);
            Route::post('/email/verification-notification', [AuthController::class, 'resendVerification'])
                ->middleware('throttle:6,1');
        });
    });

    /* ---------- Catalogue public (J3 / J4) ---------- */
    Route::get('/categories', [CategoryController::class, 'index']);
    Route::get('/categories/{slug}', [CategoryController::class, 'show']);
    Route::get('/brands', [BrandController::class, 'index']);
    Route::get('/products', [ProductController::class, 'index']);
    Route::get('/products/{slug}', [ProductController::class, 'show']);

    /* ---------- Panier (J5, client connecté OU invité via cookie) ---------- */
    Route::prefix('cart')->group(function () {
        Route::get('/', [CartController::class, 'show']);
        Route::post('/items', [CartController::class, 'add']);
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
        Route::put('/profile', [ProfileController::class, 'update']);
        Route::put('/profile/password', [ProfileController::class, 'updatePassword']);

        // Commandes
        Route::get('/orders', [OrderController::class, 'index']);
        Route::post('/orders', [OrderController::class, 'store']);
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
'@

Write-Fichier 'backend/tests/Feature/Admin/AdminManagementTest.php' @'
<?php

namespace Tests\Feature\Admin;

use App\Enums\OrderStatus;
use App\Models\Brand;
use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Notifications\OrderStatusNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class AdminManagementTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200']]);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
        $this->admin = User::factory()->admin()->create();
    }

    private function makeOrder(string $status, int $total = 100000, array $extra = []): Order
    {
        $client = User::factory()->create();
        $product = $this->makeProduct();
        $order = Order::create(array_merge([
            'reference' => Order::generateReference(),
            'user_id' => $client->id,
            'status' => $status,
            'subtotal' => $total, 'discount' => 0, 'shipping_fee' => 0, 'total' => $total,
            'shipping_address' => ['full_name' => 'A', 'phone' => 'x', 'city' => 'Ouaga'],
            'paid_at' => in_array($status, ['payee', 'expediee', 'livree'], true) ? now() : null,
        ], $extra));
        $order->items()->create([
            'product_id' => $product->id, 'product_name' => $product->name, 'product_sku' => $product->sku,
            'unit_price' => $total, 'quantity' => 2, 'line_total' => $total,
        ]);

        return $order;
    }

    private function makeProduct(int $stock = 10): Product
    {
        static $n = 0;
        $n++;
        $c = Category::firstOrCreate(['slug' => 'cat'], ['name' => 'Cat']);
        $b = Brand::firstOrCreate(['slug' => 'marque'], ['name' => 'Marque']);

        return Product::create([
            'category_id' => $c->id, 'brand_id' => $b->id, 'name' => "P{$n}", 'slug' => "p{$n}",
            'sku' => "SKU{$n}", 'price' => 50000, 'stock' => $stock, 'is_active' => true,
        ]);
    }

    public function test_un_client_n_accede_pas_au_tableau_de_bord(): void
    {
        $client = User::factory()->create();
        $this->actingAs($client, 'web')->getJson('/api/v1/admin/dashboard')->assertForbidden();
    }

    public function test_tableau_de_bord_renvoie_les_indicateurs(): void
    {
        $this->makeOrder(OrderStatus::Payee->value, 200000);
        $this->makeOrder(OrderStatus::EnAttente->value, 50000);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/dashboard')
            ->assertOk()
            ->assertJsonPath('data.today_sales', 200000)
            ->assertJsonPath('data.pending_orders', 1)
            ->assertJsonStructure(['data' => ['sales_chart', 'top_products', 'recent_orders', 'low_stock', 'out_of_stock']]);
    }

    public function test_liste_et_filtre_des_commandes(): void
    {
        $this->makeOrder(OrderStatus::Payee->value);
        $this->makeOrder(OrderStatus::EnAttente->value);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/orders')
            ->assertOk()->assertJsonPath('data.pagination.total', 2);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/orders?status=payee')
            ->assertOk()->assertJsonPath('data.pagination.total', 1);
    }

    public function test_admin_marque_une_commande_expediee_et_notifie(): void
    {
        Notification::fake();
        $order = $this->makeOrder(OrderStatus::Payee->value);

        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/orders/{$order->id}/status", ['status' => 'expediee'])
            ->assertOk()->assertJsonPath('data.status', 'expediee');

        $this->assertNotNull($order->fresh()->shipped_at);
        Notification::assertSentTo($order->user, OrderStatusNotification::class);
    }

    public function test_transition_de_statut_invalide_refusee(): void
    {
        $order = $this->makeOrder(OrderStatus::EnAttente->value);

        // en_attente -> livree n'est pas autorise
        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/orders/{$order->id}/status", ['status' => 'livree'])
            ->assertStatus(422);
    }

    public function test_annulation_admin_libere_le_stock(): void
    {
        Notification::fake();
        $order = $this->makeOrder(OrderStatus::Payee->value);
        $product = $order->items->first()->product;
        $stock = $product->stock;

        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/orders/{$order->id}/status", ['status' => 'annulee', 'reason' => 'Rupture'])
            ->assertOk();

        $this->assertSame($stock + 2, $product->fresh()->stock);
    }

    public function test_liste_des_clients(): void
    {
        User::factory()->count(3)->create();

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/customers')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 3); // l'admin lui-meme est exclu
    }

    public function test_blocage_et_deblocage_d_un_client(): void
    {
        $client = User::factory()->create();

        $this->actingAs($this->admin, 'web')->patchJson("/api/v1/admin/customers/{$client->id}/block")
            ->assertOk()->assertJsonPath('data.is_blocked', true);
        $this->assertTrue($client->fresh()->is_blocked);

        $this->actingAs($this->admin, 'web')->patchJson("/api/v1/admin/customers/{$client->id}/block")
            ->assertOk()->assertJsonPath('data.is_blocked', false);
    }

    public function test_impossible_de_bloquer_un_admin(): void
    {
        $autreAdmin = User::factory()->admin()->create();
        $this->actingAs($this->admin, 'web')->patchJson("/api/v1/admin/customers/{$autreAdmin->id}/block")
            ->assertStatus(422);
    }

    public function test_liste_des_paiements(): void
    {
        $order = $this->makeOrder(OrderStatus::Payee->value);
        $order->payment()->create([
            'provider' => 'fake', 'fedapay_transaction_id' => 'TX1', 'amount' => $order->total,
            'currency' => 'XOF', 'status' => 'approved', 'paid_at' => now(),
        ]);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/payments')
            ->assertOk()
            ->assertJsonPath('data.items.0.transaction_id', 'TX1')
            ->assertJsonPath('data.items.0.status', 'approved');
    }
}
'@

# =====================================================================
Titre "Tests"
# =====================================================================
docker compose up -d --wait mysql mongodb mailpit
Check "services"
docker compose exec -T backend php artisan optimize:clear
docker compose exec -T backend php artisan test --filter=AdminManagement
$testsBack = ($LASTEXITCODE -eq 0)

Titre "Commit"
git add -A
git commit -q -m "feat: espace admin (tableau de bord, commandes, clients, paiements) (J8)"
Info "Commit cree sur feature/admin"

if ($testsBack) {
    git checkout -q develop
    git merge -q --no-ff feature/admin -m "Merge feature/admin dans develop"
    Info "Fusionne dans develop (tests OK)."
} else {
    Alerte "Les tests ont echoue : la branche n'est PAS fusionnee. Envoyez les erreurs ci-dessus."
}

# Rechargement des services (apres le commit : ne peut plus bloquer la fusion)
docker compose up -d
docker compose restart queue scheduler

Write-Host ""
Write-Host "  J8 (back-end) termine." -ForegroundColor Green
Write-Host "  Tableau de bord : http://localhost:8000/api/v1/admin/dashboard (admin)" -ForegroundColor Green
Write-Host "  Les ecrans admin Angular (stats, commandes, clients, paiements) : script 15." -ForegroundColor Green
