# =====================================================================
#  IT Tools - J9 - Script 16 : recommandations et recherche [back-end]
#  - Evenements de navigation -> MongoDB (cookie visiteur)
#  - "Souvent achetes ensemble" (co-achats, MySQL)
#  - "Pour vous" (categories recemment consultees, MongoDB)
#  - Suggestions de recherche
#  Prerequis : J1 a J8 dans develop.
#  Lancement :  ittrun 16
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
if ($LASTEXITCODE -ne 0) { throw "Docker ne repond pas : ouvrez Docker Desktop (les tests utilisent MySQL et MongoDB)." }
Set-Location $Root
Info "Projet : $Root"

Titre "Branche feature/recommandations"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J9" }
git checkout -q develop; Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/recommandations
if ($LASTEXITCODE -eq 0) { git checkout -q feature/recommandations } else { git checkout -q -b feature/recommandations }
Check "branche"
Info "Branche : $(git branch --show-current)"

# =====================================================================
Titre "Fichiers back-end"
# =====================================================================
Write-Fichier 'backend/app/Http/Controllers/Api/V1/EventController.php' @'
<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\NavigationEventType;
use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\TrackEventRequest;
use App\Models\NavigationEvent;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Str;

/**
 * Enregistre les événements de navigation dans MongoDB pour les
 * recommandations (cahier des charges, section 12). Aucune donnée personnelle.
 */
class EventController extends Controller
{
    public const COOKIE = 'itt_visitor';

    public function track(TrackEventRequest $request): JsonResponse
    {
        $data = $request->validated();
        $visitor = $request->cookie(self::COOKIE) ?: (string) Str::uuid();

        // Pour une vue produit, on retrouve la catégorie et la marque
        if ($data['type'] === NavigationEventType::ViewProduct->value && ! empty($data['product_id'])) {
            $product = Product::find($data['product_id']);
            $data['category_id'] = $product?->category_id;
            $data['brand_id'] = $product?->brand_id;
        }

        rescue(fn () => NavigationEvent::create([
            ...$data,
            'visitor_id' => $visitor,
            'user_id' => $request->user()?->id,
        ]), null, false);

        $response = ApiResponse::success(null, null, 202);

        if (! $request->cookie(self::COOKIE)) {
            // Cookie visiteur : 1 an
            $response->cookie(self::COOKIE, $visitor, 60 * 24 * 365, '/', null, false, true, false, 'lax');
        }

        return $response;
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/RecommendationController.php' @'
<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\V1\EventController;
use App\Http\Resources\ProductListResource;
use App\Models\Product;
use App\Services\Recommendation\RecommendationService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class RecommendationController extends Controller
{
    public function __construct(private readonly RecommendationService $reco) {}

    /** Produits souvent achetés avec celui-ci (fiche produit). */
    public function related(string $slug): JsonResponse
    {
        $product = Product::active()->where('slug', $slug)->firstOrFail();

        return ApiResponse::success(
            ProductListResource::collection($this->reco->frequentlyBoughtTogether($product))
        );
    }

    /** « Pour vous » : suggestions personnalisées (accueil). */
    public function forYou(Request $request): JsonResponse
    {
        $products = $this->reco->personalized(
            $request->user()?->id,
            $request->cookie(EventController::COOKIE),
        );

        return ApiResponse::success(ProductListResource::collection($products));
    }

    /** Suggestions de recherche (saisie en direct). */
    public function suggestions(Request $request): JsonResponse
    {
        return ApiResponse::success($this->reco->searchSuggestions((string) $request->query('q', '')));
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Shop/TrackEventRequest.php' @'
<?php

namespace App\Http\Requests\Shop;

use App\Enums\NavigationEventType;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class TrackEventRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'type' => ['required', Rule::in(array_column(NavigationEventType::cases(), 'value'))],
            'product_id' => ['nullable', 'integer'],
            'category_id' => ['nullable', 'integer'],
            'query' => ['nullable', 'string', 'max:120'],
        ];
    }
}
'@

Write-Fichier 'backend/app/Services/Recommendation/RecommendationService.php' @'
<?php

namespace App\Services\Recommendation;

use App\Enums\OrderStatus;
use App\Models\NavigationEvent;
use App\Models\Product;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Recommandations (cahier des charges, section 12) :
 * - « Souvent achetés ensemble » : co-achats dans les commandes payées (MySQL)
 * - « Pour vous » : catégories récemment consultées (MongoDB)
 */
class RecommendationService
{
    private const PAID = [
        OrderStatus::Payee->value,
        OrderStatus::Expediee->value,
        OrderStatus::Livree->value,
    ];

    /** Produits fréquemment achetés avec un produit donné. */
    public function frequentlyBoughtTogether(Product $product, int $limit = 4): \Illuminate\Support\Collection
    {
        $ids = DB::table('order_items as oi1')
            ->join('order_items as oi2', function ($join) {
                $join->on('oi1.order_id', '=', 'oi2.order_id')
                    ->whereColumn('oi2.product_id', '!=', 'oi1.product_id');
            })
            ->join('orders', 'orders.id', '=', 'oi1.order_id')
            ->where('oi1.product_id', $product->id)
            ->whereIn('orders.status', self::PAID)
            ->groupBy('oi2.product_id')
            ->orderByRaw('COUNT(*) DESC')
            ->limit($limit)
            ->pluck('oi2.product_id');

        // Préserve l'ordre par fréquence (whereIn réordonnerait par id)
        $byId = Product::active()
            ->whereIn('id', $ids)
            ->with(['brand', 'category', 'mainImage'])
            ->get()
            ->keyBy('id');
        $products = collect($ids)->map(fn ($id) => $byId->get($id))->filter()->values();

        // Complément : produits de la même catégorie
        if ($products->count() < $limit) {
            $exclude = $products->pluck('id')->push($product->id)->all();
            $extra = Product::active()
                ->where('category_id', $product->category_id)
                ->whereNotIn('id', $exclude)
                ->with(['brand', 'category', 'mainImage'])
                ->orderByDesc('is_featured')
                ->limit($limit - $products->count())
                ->get();
            $products = $products->merge($extra);
        }

        return $products;
    }

    /** Suggestions personnalisées à partir de l'historique de navigation. */
    public function personalized(?int $userId, ?string $visitorId, int $limit = 8): Collection
    {
        $categoryIds = [];
        $viewedProductIds = [];

        if ($userId || $visitorId) {
            $events = rescue(fn () => NavigationEvent::query()
                ->where(function ($q) use ($userId, $visitorId) {
                    if ($userId) {
                        $q->orWhere('user_id', $userId);
                    }
                    if ($visitorId) {
                        $q->orWhere('visitor_id', $visitorId);
                    }
                })
                ->orderByDesc('created_at')
                ->limit(50)
                ->get(), collect(), false);

            $categoryIds = $events->pluck('category_id')->filter()->unique()->values()->all();
            $viewedProductIds = $events->pluck('product_id')->filter()->unique()->values()->all();
        }

        $query = Product::active()->with(['brand', 'category', 'mainImage']);

        if ($categoryIds !== []) {
            $query->whereIn('category_id', $categoryIds)->whereNotIn('id', $viewedProductIds);
        } else {
            // Visiteur sans historique : produits mis en avant
            $query->where('is_featured', true);
        }

        $products = $query->orderByDesc('is_featured')->latest()->limit($limit)->get();

        // Repli si rien ne ressort
        if ($products->isEmpty()) {
            $products = Product::active()
                ->with(['brand', 'category', 'mainImage'])
                ->orderByDesc('is_featured')
                ->latest()
                ->limit($limit)
                ->get();
        }

        return $products;
    }

    /** Suggestions de recherche : noms de produits et catégories. */
    public function searchSuggestions(string $term, int $limit = 6): array
    {
        $term = trim($term);
        if (mb_strlen($term) < 2) {
            return ['products' => [], 'categories' => []];
        }

        $products = Product::active()
            ->where('name', 'like', "%{$term}%")
            ->limit($limit)
            ->get(['slug', 'name'])
            ->map(fn ($p) => ['slug' => $p->slug, 'name' => $p->name])
            ->all();

        $categories = \App\Models\Category::query()
            ->where('is_active', true)
            ->where('name', 'like', "%{$term}%")
            ->limit(4)
            ->get(['slug', 'name'])
            ->map(fn ($c) => ['slug' => $c->slug, 'name' => $c->name])
            ->all();

        return ['products' => $products, 'categories' => $categories];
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
use App\Http\Controllers\Api\V1\EventController;
use App\Http\Controllers\Api\V1\ChatController;
use App\Http\Controllers\Api\V1\FavoriteController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\ProductController;
use App\Http\Controllers\Api\V1\RecommendationController;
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
    Route::get('/products/{slug}/related', [RecommendationController::class, 'related']);
    Route::get('/recommendations', [RecommendationController::class, 'forYou']);
    Route::get('/search/suggestions', [RecommendationController::class, 'suggestions']);
    Route::post('/events', [EventController::class, 'track'])->middleware('throttle:120,1');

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

Write-Fichier 'backend/tests/Feature/Reco/RecommendationTest.php' @'
<?php

namespace Tests\Feature\Reco;

use App\Enums\OrderStatus;
use App\Models\Brand;
use App\Models\Category;
use App\Models\NavigationEvent;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RecommendationTest extends TestCase
{
    use RefreshDatabase;

    private Category $category;

    private Brand $brand;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Accept' => 'application/json']);
        // MongoDB n'est pas rafraichi par RefreshDatabase : on nettoie la collection
        rescue(fn () => NavigationEvent::query()->delete());

        $this->category = Category::create(['name' => 'Périphériques', 'slug' => 'peripheriques']);
        $this->brand = Brand::create(['name' => 'Zenkey', 'slug' => 'zenkey']);
    }

    private function product(string $slug): Product
    {
        return Product::create([
            'category_id' => $this->category->id, 'brand_id' => $this->brand->id,
            'name' => ucfirst($slug), 'slug' => $slug, 'sku' => strtoupper($slug),
            'price' => 50000, 'stock' => 10, 'is_active' => true,
        ]);
    }

    private function paidOrderWith(array $productIds): void
    {
        $user = User::factory()->create();
        $order = Order::create([
            'reference' => Order::generateReference(), 'user_id' => $user->id,
            'status' => OrderStatus::Payee->value, 'subtotal' => 100000, 'discount' => 0,
            'shipping_fee' => 0, 'total' => 100000, 'shipping_address' => ['full_name' => 'A', 'phone' => 'x', 'city' => 'O'],
            'paid_at' => now(),
        ]);
        foreach ($productIds as $pid) {
            $order->items()->create([
                'product_id' => $pid, 'product_name' => 'P', 'product_sku' => 'S',
                'unit_price' => 50000, 'quantity' => 1, 'line_total' => 50000,
            ]);
        }
    }

    public function test_souvent_achetes_ensemble(): void
    {
        $clavier = $this->product('clavier');
        $souris = $this->product('souris');
        $tapis = $this->product('tapis');
        $autre = $this->product('ecran');

        // clavier + souris achetés ensemble 2 fois, clavier + tapis 1 fois
        $this->paidOrderWith([$clavier->id, $souris->id]);
        $this->paidOrderWith([$clavier->id, $souris->id]);
        $this->paidOrderWith([$clavier->id, $tapis->id]);

        $response = $this->getJson('/api/v1/products/clavier/related')->assertOk();
        $slugs = collect($response->json('data'))->pluck('slug');

        $this->assertSame('souris', $slugs->first()); // le plus fréquent en tête
        $this->assertTrue($slugs->contains('tapis'));
        $this->assertFalse($slugs->contains('clavier')); // pas lui-même
    }

    public function test_related_complete_avec_la_meme_categorie(): void
    {
        $this->product('produit-a');
        $this->product('produit-b');

        // Aucun achat : on complète avec la même catégorie
        $this->getJson('/api/v1/products/produit-a/related')
            ->assertOk()
            ->assertJsonPath('data.0.slug', 'produit-b');
    }

    public function test_suggestions_de_recherche(): void
    {
        $this->product('clavier-mecanique');
        $this->product('souris-gamer');

        $this->getJson('/api/v1/search/suggestions?q=clav')
            ->assertOk()
            ->assertJsonPath('data.products.0.slug', 'clavier-mecanique')
            ->assertJsonCount(0, 'data.categories'); // aucune categorie ne matche "clav"
    }

    public function test_suggestions_ignore_les_termes_trop_courts(): void
    {
        $this->getJson('/api/v1/search/suggestions?q=a')
            ->assertOk()
            ->assertJsonCount(0, 'data.products');
    }

    public function test_recommandations_par_defaut_sur_produits_en_avant(): void
    {
        $this->product('normal');
        $vedette = $this->product('vedette');
        $vedette->update(['is_featured' => true]);

        $this->getJson('/api/v1/recommendations')
            ->assertOk()
            ->assertJsonPath('data.0.slug', 'vedette');
    }

    public function test_enregistrement_d_un_evenement_de_navigation(): void
    {
        $produit = $this->product('clavier');

        $response = $this->postJson('/api/v1/events', ['type' => 'view_product', 'product_id' => $produit->id])
            ->assertStatus(202);
        $response->assertCookie('itt_visitor');

        $count = rescue(fn () => NavigationEvent::query()->where('product_id', $produit->id)->count(), 0, false);
        $this->assertSame(1, $count);
    }

    public function test_recommandations_personnalisees_selon_l_historique(): void
    {
        $vise = $this->product('dans-categorie');
        // Une autre categorie avec un produit a NE PAS recommander en priorite
        $autreCat = Category::create(['name' => 'Stockage', 'slug' => 'stockage']);
        Product::create([
            'category_id' => $autreCat->id, 'brand_id' => $this->brand->id,
            'name' => 'Cle USB', 'slug' => 'cle-usb', 'sku' => 'USB', 'price' => 9000, 'stock' => 5, 'is_active' => true,
        ]);

        // Le visiteur a consulte la categorie "peripheriques"
        rescue(fn () => NavigationEvent::create([
            'visitor_id' => 'visiteur-test', 'type' => 'view_category', 'category_id' => $this->category->id,
        ]));

        $response = $this->withCookie('itt_visitor', 'visiteur-test')
            ->getJson('/api/v1/recommendations')
            ->assertOk();

        $slugs = collect($response->json('data'))->pluck('slug');
        $this->assertTrue($slugs->contains('dans-categorie'));
        $this->assertFalse($slugs->contains('cle-usb'));
    }
}
'@

# =====================================================================
Titre "Tests"
# =====================================================================
docker compose up -d --wait mysql mongodb mailpit
Check "services"
docker compose exec -T backend php artisan optimize:clear
docker compose exec -T backend php artisan test --filter=Recommendation
$testsBack = ($LASTEXITCODE -eq 0)

Titre "Commit"
git add -A
git commit -q -m "feat: recommandations (co-achats, MongoDB) et suggestions de recherche (J9)"
Info "Commit cree sur feature/recommandations"

if ($testsBack) {
    git checkout -q develop
    git merge -q --no-ff feature/recommandations -m "Merge feature/recommandations dans develop"
    Info "Fusionne dans develop (tests OK)."
} else {
    Alerte "Les tests ont echoue : la branche n'est PAS fusionnee. Envoyez les erreurs ci-dessus."
}

docker compose up -d

Write-Host ""
Write-Host "  J9 (back-end) termine." -ForegroundColor Green
Write-Host "  Souvent achetes ensemble : http://localhost:8000/api/v1/products/<slug>/related" -ForegroundColor Green
Write-Host "  Suggestions : http://localhost:8000/api/v1/search/suggestions?q=cla" -ForegroundColor Green
Write-Host "  Les sections Angular (produits lies, 'pour vous', autocompletion) : script 17." -ForegroundColor Green
