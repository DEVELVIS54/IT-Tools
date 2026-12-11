# =====================================================================
#  IT Tools - J3 - Script 05 : back-end du catalogue + gestion admin
#  - Catalogue public : categories, marques, produits (recherche,
#    filtres prix/marque/dispo, tri, pagination), fiche produit
#  - Admin : CRUD produits, categories, marques ; stock ; photos
#    (recadrage carre, 3 tailles WebP, Intervention Image)
#  - Journal des actions admin, tests Laravel
#  Lancement :
#    powershell -ExecutionPolicy Bypass -File .\05-catalogue-backend.ps1
#    (option) -Root "C:\Users\elvis\Desktop\it-tools"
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
if (-not (Test-Path (Join-Path $Root 'backend\artisan'))) { throw "Projet introuvable dans $Root : verifiez le chemin (-Root)." }
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker ne repond pas : ouvrez Docker Desktop et attendez 'Engine running'." }
Set-Location $Root
Info "Projet : $Root"

# --- 1. Branche Git --------------------------------------------------
Titre "Branche feature/catalogue"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -q -m "chore: modifications locales avant J3" }
git checkout -q develop; Check "git checkout develop"
git show-ref --verify --quiet refs/heads/feature/catalogue
if ($LASTEXITCODE -eq 0) { git checkout -q feature/catalogue } else { git checkout -q -b feature/catalogue }
Check "branche catalogue"
Info "Branche : $(git branch --show-current)"

# --- 2. Dependance : traitement d'images -----------------------------
Titre "Intervention Image (traitement des photos)"
docker compose up -d --wait mysql mongodb mailpit
Check "services de base"
docker compose run --rm --no-deps backend composer require intervention/image:^3.0 --no-interaction
Check "composer require intervention/image"

# =====================================================================
Titre "Fichiers back-end"
# =====================================================================
Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminBrandController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Catalog\BrandRequest;
use App\Http\Resources\BrandResource;
use App\Models\Brand;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class AdminBrandController extends Controller
{
    public function index(): JsonResponse
    {
        $brands = Brand::query()->withCount('products')->orderBy('name')->get();

        return ApiResponse::success(BrandResource::collection($brands));
    }

    public function store(BrandRequest $request): JsonResponse
    {
        $data = $request->validated();
        $data['slug'] ??= $this->uniqueSlug($data['name']);

        $brand = Brand::query()->create($data);
        AdminLogger::log($request->user(), 'brand.created', $brand, $data, $request);

        return ApiResponse::success(new BrandResource($brand), 'Marque créée.', 201);
    }

    public function update(BrandRequest $request, Brand $brand): JsonResponse
    {
        $brand->update($request->validated());
        AdminLogger::log($request->user(), 'brand.updated', $brand, $brand->getChanges(), $request);

        return ApiResponse::success(new BrandResource($brand), 'Marque mise à jour.');
    }

    public function destroy(Request $request, Brand $brand): JsonResponse
    {
        if ($brand->products()->exists()) {
            return ApiResponse::error('Cette marque est utilisée par des produits.', null, 422);
        }

        $brand->delete();
        AdminLogger::log($request->user(), 'brand.deleted', $brand, null, $request);

        return ApiResponse::success(null, 'Marque supprimée.');
    }

    private function uniqueSlug(string $name): string
    {
        $base = Str::slug($name);
        $slug = $base;
        $i = 2;
        while (Brand::query()->where('slug', $slug)->exists()) {
            $slug = "{$base}-{$i}";
            $i++;
        }

        return $slug;
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminCategoryController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Catalog\CategoryRequest;
use App\Http\Resources\CategoryResource;
use App\Models\Category;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class AdminCategoryController extends Controller
{
    public function index(): JsonResponse
    {
        $categories = Category::query()
            ->withCount('products')
            ->orderBy('position')
            ->get();

        return ApiResponse::success(CategoryResource::collection($categories));
    }

    public function store(CategoryRequest $request): JsonResponse
    {
        $data = $request->validated();
        $data['slug'] ??= $this->uniqueSlug($data['name']);

        $category = Category::query()->create($data);
        AdminLogger::log($request->user(), 'category.created', $category, $data, $request);

        return ApiResponse::success(new CategoryResource($category), 'Catégorie créée.', 201);
    }

    public function update(CategoryRequest $request, Category $category): JsonResponse
    {
        $category->update($request->validated());
        AdminLogger::log($request->user(), 'category.updated', $category, $category->getChanges(), $request);

        return ApiResponse::success(new CategoryResource($category), 'Catégorie mise à jour.');
    }

    public function destroy(Request $request, Category $category): JsonResponse
    {
        if ($category->products()->exists()) {
            return ApiResponse::error('Cette catégorie contient des produits : videz-la ou désactivez-la.', null, 422);
        }

        $category->delete();
        AdminLogger::log($request->user(), 'category.deleted', $category, null, $request);

        return ApiResponse::success(null, 'Catégorie supprimée.');
    }

    private function uniqueSlug(string $name): string
    {
        $base = Str::slug($name);
        $slug = $base;
        $i = 2;
        while (Category::query()->where('slug', $slug)->exists()) {
            $slug = "{$base}-{$i}";
            $i++;
        }

        return $slug;
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminProductController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Catalog\ProductStoreRequest;
use App\Http\Requests\Catalog\ProductUpdateRequest;
use App\Http\Requests\Catalog\StockUpdateRequest;
use App\Http\Resources\ProductListResource;
use App\Http\Resources\ProductResource;
use App\Models\Product;
use App\Services\Catalog\ImageService;
use App\Services\Catalog\ProductQuery;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class AdminProductController extends Controller
{
    public function __construct(
        private readonly ProductQuery $query,
        private readonly ImageService $images,
    ) {}

    /** Liste admin : inclut les produits inactifs, filtres stock et statut. */
    public function index(Request $request): JsonResponse
    {
        $page = $this->query->paginate($request, adminScope: true);

        return ApiResponse::success([
            'items' => ProductListResource::collection($page->items()),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Product $product): JsonResponse
    {
        $product->load(['category', 'brand', 'images']);

        return ApiResponse::success(new ProductResource($product));
    }

    public function store(ProductStoreRequest $request): JsonResponse
    {
        $data = $request->validated();
        $data['slug'] = $this->uniqueSlug($data['name']);

        $product = Product::query()->create($data);
        AdminLogger::log($request->user(), 'product.created', $product, $data, $request);

        return ApiResponse::success(
            new ProductResource($product->load(['category', 'brand', 'images'])),
            'Produit créé.',
            201
        );
    }

    public function update(ProductUpdateRequest $request, Product $product): JsonResponse
    {
        $product->fill($request->validated());

        // Le slug suit le nom seulement s'il change
        if ($product->isDirty('name')) {
            $product->slug = $this->uniqueSlug($product->name, $product->id);
        }
        $changes = $product->getDirty();
        $product->save();

        AdminLogger::log($request->user(), 'product.updated', $product, $changes, $request);

        return ApiResponse::success(
            new ProductResource($product->load(['category', 'brand', 'images'])),
            'Produit mis à jour.'
        );
    }

    /** Mise à jour rapide du stock et du seuil d'alerte. */
    public function updateStock(StockUpdateRequest $request, Product $product): JsonResponse
    {
        $product->update($request->validated());
        AdminLogger::log($request->user(), 'product.stock_updated', $product, $request->validated(), $request);

        return ApiResponse::success(new ProductResource($product), 'Stock mis à jour.');
    }

    /** Suppression douce : le produit reste lié aux anciennes commandes. */
    public function destroy(Request $request, Product $product): JsonResponse
    {
        $product->delete();
        AdminLogger::log($request->user(), 'product.deleted', $product, null, $request);

        return ApiResponse::success(null, 'Produit supprimé (restaurable).');
    }

    public function restore(Request $request, int $id): JsonResponse
    {
        $product = Product::onlyTrashed()->findOrFail($id);
        $product->restore();
        AdminLogger::log($request->user(), 'product.restored', $product, null, $request);

        return ApiResponse::success(new ProductResource($product), 'Produit restauré.');
    }

    private function uniqueSlug(string $name, ?int $ignoreId = null): string
    {
        $base = Str::slug($name);
        $slug = $base;
        $i = 2;
        while (
            Product::withTrashed()
                ->where('slug', $slug)
                ->when($ignoreId, fn ($q) => $q->whereKeyNot($ignoreId))
                ->exists()
        ) {
            $slug = "{$base}-{$i}";
            $i++;
        }

        return $slug;
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/Admin/AdminProductImageController.php' @'
<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Catalog\ProductImageRequest;
use App\Http\Resources\ProductImageResource;
use App\Models\Product;
use App\Models\ProductImage;
use App\Services\Catalog\ImageService;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class AdminProductImageController extends Controller
{
    public function __construct(private readonly ImageService $images) {}

    /** Ajoute une photo (recadrage carré, 3 tailles WebP, cf. ImageService). */
    public function store(ProductImageRequest $request, Product $product): JsonResponse
    {
        $product->loadMissing('brand');
        $image = $this->images->addToProduct($product, $request->file('image'), $request->input('alt'));
        AdminLogger::log($request->user(), 'product.image_added', $product, ['image_id' => $image->id], $request);

        return ApiResponse::success(new ProductImageResource($image), 'Photo ajoutée.', 201);
    }

    public function destroy(Request $request, Product $product, ProductImage $image): JsonResponse
    {
        abort_unless($image->product_id === $product->id, 404, 'Photo introuvable.');

        $this->images->delete($image);
        AdminLogger::log($request->user(), 'product.image_deleted', $product, ['image_id' => $image->id], $request);

        return ApiResponse::success(null, 'Photo supprimée.');
    }

    /** Réordonne les photos (glisser-déposer) : liste d'identifiants dans l'ordre voulu. */
    public function reorder(Request $request, Product $product): JsonResponse
    {
        $ids = $request->input('order', []);
        if (! is_array($ids) || $ids === []) {
            throw ValidationException::withMessages(['order' => 'Fournissez la liste ordonnée des identifiants.']);
        }

        $owned = $product->images()->pluck('id')->all();
        foreach ($ids as $position => $id) {
            if (in_array((int) $id, $owned, true)) {
                ProductImage::query()->whereKey((int) $id)->update(['position' => $position]);
            }
        }

        return ApiResponse::success(
            ProductImageResource::collection($product->images()->get()),
            'Ordre des photos mis à jour.'
        );
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/BrandController.php' @'
<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\BrandResource;
use App\Models\Brand;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;

class BrandController extends Controller
{
    /** Marques ayant au moins un produit actif, pour les filtres du catalogue. */
    public function index(): JsonResponse
    {
        $brands = Brand::query()
            ->whereHas('products', fn ($q) => $q->active())
            ->withCount(['products' => fn ($q) => $q->active()])
            ->orderBy('name')
            ->get();

        return ApiResponse::success(BrandResource::collection($brands));
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/CategoryController.php' @'
<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\CategoryResource;
use App\Models\Category;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;

class CategoryController extends Controller
{
    /** Les 8 catégories actives, pour le menu et la page d'accueil. */
    public function index(): JsonResponse
    {
        $categories = Category::query()
            ->active()
            ->withCount(['products' => fn ($q) => $q->active()])
            ->get();

        return ApiResponse::success(CategoryResource::collection($categories));
    }

    public function show(string $slug): JsonResponse
    {
        $category = Category::query()->where('slug', $slug)->where('is_active', true)->firstOrFail();

        return ApiResponse::success(new CategoryResource($category));
    }
}
'@

Write-Fichier 'backend/app/Http/Controllers/Api/V1/ProductController.php' @'
<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductListResource;
use App\Http\Resources\ProductResource;
use App\Models\Product;
use App\Services\Catalog\ProductQuery;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ProductController extends Controller
{
    public function __construct(private readonly ProductQuery $query) {}

    /** Liste paginée avec recherche, filtres (catégorie, marque, prix, dispo) et tri. */
    public function index(Request $request): JsonResponse
    {
        $page = $this->query->paginate($request);

        return ApiResponse::success([
            'items' => ProductListResource::collection($page->items()),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    /** Fiche produit par slug (produit actif uniquement). */
    public function show(string $slug): JsonResponse
    {
        $product = Product::query()
            ->active()
            ->with(['category', 'brand', 'images'])
            ->where('slug', $slug)
            ->firstOrFail();

        return ApiResponse::success(new ProductResource($product));
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Catalog/BrandRequest.php' @'
<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class BrandRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $brandId = $this->route('brand')?->id;

        return [
            'name' => ['required', 'string', 'max:120'],
            'logo_url' => ['nullable', 'url', 'max:255'],
            'slug' => [
                'sometimes', 'string', 'max:140', 'alpha_dash',
                Rule::unique('brands', 'slug')->ignore($brandId),
            ],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Catalog/CategoryRequest.php' @'
<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CategoryRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $categoryId = $this->route('category')?->id;

        return [
            'name' => ['required', 'string', 'max:120'],
            'description' => ['nullable', 'string', 'max:500'],
            'image_url' => ['nullable', 'url', 'max:255'],
            'position' => ['sometimes', 'integer', 'min:0', 'max:9999'],
            'is_active' => ['sometimes', 'boolean'],
            'slug' => [
                'sometimes', 'string', 'max:140', 'alpha_dash',
                Rule::unique('categories', 'slug')->ignore($categoryId),
            ],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Catalog/ProductImageRequest.php' @'
<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** Règles d'upload : jpg/png/webp, 800 px minimum, 5 Mo maximum (cahier 18.3). */
class ProductImageRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'image' => [
                'required',
                'image',
                Rule::file()
                    ->types(['jpg', 'jpeg', 'png', 'webp'])
                    ->max(5 * 1024), // Ko
                'dimensions:min_width=800,min_height=800',
            ],
            'alt' => ['nullable', 'string', 'max:200'],
        ];
    }

    public function messages(): array
    {
        return [
            'image.dimensions' => 'La photo doit faire au moins 800 × 800 pixels.',
            'image.max' => 'La photo ne doit pas dépasser 5 Mo.',
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Catalog/ProductStoreRequest.php' @'
<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ProductStoreRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'category_id' => ['required', 'integer', Rule::exists('categories', 'id')],
            'brand_id' => ['required', 'integer', Rule::exists('brands', 'id')],
            'name' => ['required', 'string', 'max:200'],
            'sku' => ['required', 'string', 'max:60', 'alpha_dash', Rule::unique('products', 'sku')],
            'short_description' => ['nullable', 'string', 'max:300'],
            'description' => ['nullable', 'string', 'max:5000'],
            'price' => ['required', 'integer', 'min:0', 'max:100000000'],
            'compare_at_price' => ['nullable', 'integer', 'gt:price', 'max:100000000'],
            'stock' => ['required', 'integer', 'min:0', 'max:1000000'],
            'low_stock_threshold' => ['sometimes', 'integer', 'min:0', 'max:1000'],
            'specs' => ['nullable', 'array'],
            'specs.*' => ['nullable', 'string', 'max:255'],
            'is_featured' => ['sometimes', 'boolean'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Catalog/ProductUpdateRequest.php' @'
<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ProductUpdateRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $productId = $this->route('product')?->id;

        return [
            'category_id' => ['sometimes', 'integer', Rule::exists('categories', 'id')],
            'brand_id' => ['sometimes', 'integer', Rule::exists('brands', 'id')],
            'name' => ['sometimes', 'string', 'max:200'],
            'sku' => ['sometimes', 'string', 'max:60', 'alpha_dash', Rule::unique('products', 'sku')->ignore($productId)],
            'short_description' => ['nullable', 'string', 'max:300'],
            'description' => ['nullable', 'string', 'max:5000'],
            'price' => ['sometimes', 'integer', 'min:0', 'max:100000000'],
            'compare_at_price' => ['nullable', 'integer', 'gt:price', 'max:100000000'],
            'stock' => ['sometimes', 'integer', 'min:0', 'max:1000000'],
            'low_stock_threshold' => ['sometimes', 'integer', 'min:0', 'max:1000'],
            'specs' => ['nullable', 'array'],
            'specs.*' => ['nullable', 'string', 'max:255'],
            'is_featured' => ['sometimes', 'boolean'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Requests/Catalog/StockUpdateRequest.php' @'
<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;

class StockUpdateRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'stock' => ['required', 'integer', 'min:0', 'max:1000000'],
            'low_stock_threshold' => ['sometimes', 'integer', 'min:0', 'max:1000'],
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Resources/BrandResource.php' @'
<?php

namespace App\Http\Resources;

use App\Models\Brand;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Brand
 */
class BrandResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'logo_url' => $this->logo_url,
            'products_count' => $this->whenCounted('products'),
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Resources/CategoryResource.php' @'
<?php

namespace App\Http\Resources;

use App\Models\Category;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Category
 */
class CategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'description' => $this->description,
            'image_url' => $this->image_url,
            'position' => $this->position,
            'is_active' => $this->is_active,
            'products_count' => $this->whenCounted('products'),
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Resources/ProductImageResource.php' @'
<?php

namespace App\Http\Resources;

use App\Models\ProductImage;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin ProductImage
 */
class ProductImageResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'url_small' => $this->url_small,
            'url_medium' => $this->url_medium,
            'url_large' => $this->url_large,
            'alt' => $this->alt,
            'position' => $this->position,
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Resources/ProductListResource.php' @'
<?php

namespace App\Http\Resources;

use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Version allégée pour les listes et les grilles (cartes produit).
 *
 * @mixin Product
 */
class ProductListResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'price' => $this->price,
            'compare_at_price' => $this->compare_at_price,
            'discount_percent' => $this->discountPercent(),
            'in_stock' => $this->isInStock(),
            'is_featured' => $this->is_featured,
            'brand' => $this->whenLoaded('brand', fn () => $this->brand?->name),
            'category' => $this->whenLoaded('category', fn () => [
                'name' => $this->category?->name,
                'slug' => $this->category?->slug,
            ]),
            'image' => $this->whenLoaded('mainImage', fn () => $this->mainImage ? [
                'url_small' => $this->mainImage->url_small,
                'alt' => $this->mainImage->alt,
            ] : null),
        ];
    }
}
'@

Write-Fichier 'backend/app/Http/Resources/ProductResource.php' @'
<?php

namespace App\Http\Resources;

use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Fiche produit complète.
 *
 * @mixin Product
 */
class ProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'sku' => $this->sku,
            'short_description' => $this->short_description,
            'description' => $this->description,
            'price' => $this->price,
            'compare_at_price' => $this->compare_at_price,
            'discount_percent' => $this->discountPercent(),
            'stock' => $this->stock,
            'in_stock' => $this->isInStock(),
            'low_stock' => $this->isLowStock(),
            'is_featured' => $this->is_featured,
            'is_active' => $this->is_active,
            'specs' => $this->specs ?? [],
            'category' => new CategoryResource($this->whenLoaded('category')),
            'brand' => new BrandResource($this->whenLoaded('brand')),
            'images' => ProductImageResource::collection($this->whenLoaded('images')),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
'@

Write-Fichier 'backend/app/Providers/CatalogServiceProvider.php' @'
<?php

namespace App\Providers;

use Illuminate\Support\ServiceProvider;
use Intervention\Image\Drivers\Gd\Driver;
use Intervention\Image\ImageManager;

class CatalogServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Pilote GD (installé dans l'image Docker) pour Intervention Image v3
        $this->app->singleton(ImageManager::class, fn () => new ImageManager(new Driver));
    }

    public function boot(): void
    {
        //
    }
}
'@

Write-Fichier 'backend/app/Services/Catalog/ImageService.php' @'
<?php

namespace App\Services\Catalog;

use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Intervention\Image\ImageManager;
use Intervention\Image\Interfaces\ImageInterface;

/**
 * Traitement des photos produit à l'envoi (cahier des charges, section 18.3) :
 * recadrage carré, 3 tailles (400 / 800 / 1600), conversion WebP, nom régénéré.
 */
class ImageService
{
    /** @var array<string, int> */
    private const SIZES = ['small' => 400, 'medium' => 800, 'large' => 1600];

    private const DISK = 'public';

    public function __construct(private readonly ImageManager $manager) {}

    public function addToProduct(Product $product, UploadedFile $file, ?string $alt = null): ProductImage
    {
        $base = 'products/'.$product->id.'/'.Str::uuid()->toString();
        $urls = [];

        foreach (self::SIZES as $name => $size) {
            $image = $this->manager->read($file->getRealPath());
            $this->toSquare($image, $size);

            $path = "{$base}-{$size}.webp";
            Storage::disk(self::DISK)->put($path, (string) $image->toWebp(82));
            $urls[$name] = $this->publicUrl($path);
        }

        $position = (int) $product->images()->max('position');
        $position = $product->images()->exists() ? $position + 1 : 0;

        return $product->images()->create([
            'url_small' => $urls['small'],
            'url_medium' => $urls['medium'],
            'url_large' => $urls['large'],
            'alt' => $alt ?: ($product->brand?->name.' '.$product->name),
            'position' => $position,
        ]);
    }

    public function delete(ProductImage $image): void
    {
        foreach ([$image->url_small, $image->url_medium, $image->url_large] as $url) {
            $path = $this->pathFromUrl($url);
            if ($path !== null && Storage::disk(self::DISK)->exists($path)) {
                Storage::disk(self::DISK)->delete($path);
            }
        }
        $image->delete();
    }

    /** Recadrage carré centré (couvre, puis redimensionne). */
    private function toSquare(ImageInterface $image, int $size): void
    {
        $image->coverDown($size, $size);
    }

    private function publicUrl(string $path): string
    {
        // URL absolue (http://localhost:8000/storage/...) : lisible directement par le navigateur
        return rtrim((string) config('app.url'), '/').Storage::disk(self::DISK)->url($path);
    }

    private function pathFromUrl(?string $url): ?string
    {
        if (! $url) {
            return null;
        }
        $marker = '/storage/';
        $pos = strpos($url, $marker);

        return $pos === false ? null : substr($url, $pos + strlen($marker));
    }
}
'@

Write-Fichier 'backend/app/Services/Catalog/ProductQuery.php' @'
<?php

namespace App\Services\Catalog;

use App\Models\Product;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;

/**
 * Construit la requête du catalogue à partir des filtres, du tri et de la pagination.
 * Toutes les entrées viennent du client : elles sont validées ou typées ici.
 */
class ProductQuery
{
    private const PER_PAGE = 20;

    private const SORTS = [
        'recent' => ['created_at', 'desc'],
        'prix_asc' => ['price', 'asc'],
        'prix_desc' => ['price', 'desc'],
        'nom' => ['name', 'asc'],
        'populaire' => ['sales_count', 'desc'],
    ];

    /**
     * @param  bool  $adminScope  true : inclut les produits inactifs (espace admin)
     */
    public function paginate(Request $request, bool $adminScope = false): LengthAwarePaginator
    {
        $query = Product::query()
            ->with(['brand', 'category', 'mainImage'])
            ->when(! $adminScope, fn (Builder $q) => $q->active());

        $this->applyFilters($query, $request);
        $this->applySort($query, $request, $adminScope);

        $perPage = (int) $request->integer('per_page', self::PER_PAGE);
        $perPage = max(1, min($perPage, 60));

        return $query->paginate($perPage)->withQueryString();
    }

    private function applyFilters(Builder $query, Request $request): void
    {
        // Recherche plein texte simple (nom, description courte, SKU)
        if ($search = trim((string) $request->query('q', ''))) {
            $query->where(function (Builder $q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                    ->orWhere('short_description', 'like', "%{$search}%")
                    ->orWhere('sku', 'like', "%{$search}%");
            });
        }

        // Catégorie par slug ou identifiant
        if ($category = $request->query('category')) {
            $query->whereHas('category', fn (Builder $q) => is_numeric($category)
                ? $q->whereKey((int) $category)
                : $q->where('slug', $category));
        }

        // Marques : une ou plusieurs (brand=novatek,kyron)
        $brands = $this->asList($request->query('brand'));
        if ($brands !== []) {
            $query->whereHas('brand', fn (Builder $q) => $q->whereIn('slug', $brands)->orWhereIn('id', array_filter($brands, 'is_numeric')));
        }

        // Fourchette de prix (FCFA)
        if (($min = $request->query('price_min')) !== null && is_numeric($min)) {
            $query->where('price', '>=', (int) $min);
        }
        if (($max = $request->query('price_max')) !== null && is_numeric($max)) {
            $query->where('price', '<=', (int) $max);
        }

        // Disponibilité
        if ($request->boolean('in_stock')) {
            $query->where('stock', '>', 0);
        }

        // Produits mis en avant
        if ($request->boolean('featured')) {
            $query->where('is_featured', true);
        }

        // Admin : filtre par statut d'activité
        if (($active = $request->query('active')) !== null && $active !== '') {
            $query->where('is_active', filter_var($active, FILTER_VALIDATE_BOOLEAN));
        }

        // Admin : filtre rupture / stock faible
        if ($request->query('stock_state') === 'out') {
            $query->where('stock', 0);
        } elseif ($request->query('stock_state') === 'low') {
            $query->whereColumn('stock', '<=', 'low_stock_threshold')->where('stock', '>', 0);
        }
    }

    private function applySort(Builder $query, Request $request, bool $adminScope): void
    {
        $key = (string) $request->query('sort', $adminScope ? 'recent' : 'populaire');
        [$column, $direction] = self::SORTS[$key] ?? self::SORTS[$adminScope ? 'recent' : 'populaire'];

        $query->orderBy($column, $direction)->orderBy('id', 'desc');
    }

    /** @return list<string> */
    private function asList(mixed $value): array
    {
        if (is_array($value)) {
            return array_values(array_filter(array_map('strval', $value)));
        }
        if (is_string($value) && $value !== '') {
            return array_values(array_filter(array_map('trim', explode(',', $value))));
        }

        return [];
    }
}
'@

Write-Fichier 'backend/app/Support/AdminLogger.php' @'
<?php

namespace App\Support;

use App\Models\AdminLog;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;

/** Journal des actions admin (cahier des charges, section 15.6). */
final class AdminLogger
{
    public static function log(?User $admin, string $action, ?Model $subject = null, ?array $changes = null, ?Request $request = null): void
    {
        AdminLog::query()->create([
            'admin_id' => $admin?->id,
            'action' => $action,
            'subject_type' => $subject ? $subject::class : null,
            'subject_id' => $subject?->getKey(),
            'changes' => $changes,
            'ip_address' => $request?->ip(),
        ]);
    }
}
'@

Write-Fichier 'backend/routes/api.php' @'
<?php

use App\Http\Controllers\Api\V1\Admin\AdminBrandController;
use App\Http\Controllers\Api\V1\Admin\AdminCategoryController;
use App\Http\Controllers\Api\V1\Admin\AdminProductController;
use App\Http\Controllers\Api\V1\Admin\AdminProductImageController;
use App\Http\Controllers\Api\V1\Auth\AuthController;
use App\Http\Controllers\Api\V1\Auth\PasswordResetController;
use App\Http\Controllers\Api\V1\Auth\VerifyEmailController;
use App\Http\Controllers\Api\V1\BrandController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\ProductController;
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

    /* ---------- Catalogue public (J3 / J4) ---------- */
    Route::get('/categories', [CategoryController::class, 'index']);
    Route::get('/categories/{slug}', [CategoryController::class, 'show']);
    Route::get('/brands', [BrandController::class, 'index']);
    Route::get('/products', [ProductController::class, 'index']);
    Route::get('/products/{slug}', [ProductController::class, 'show']);

    /* ---------- Espace administrateur ---------- */
    Route::middleware(['auth:sanctum', 'not.blocked', 'admin'])->prefix('admin')->group(function () {
        Route::get('/ping', fn () => ApiResponse::success(['role' => 'admin'], 'Accès administrateur autorisé.'));

        // Catégories
        Route::get('/categories', [AdminCategoryController::class, 'index']);
        Route::post('/categories', [AdminCategoryController::class, 'store']);
        Route::put('/categories/{category}', [AdminCategoryController::class, 'update']);
        Route::delete('/categories/{category}', [AdminCategoryController::class, 'destroy']);

        // Marques
        Route::get('/brands', [AdminBrandController::class, 'index']);
        Route::post('/brands', [AdminBrandController::class, 'store']);
        Route::put('/brands/{brand}', [AdminBrandController::class, 'update']);
        Route::delete('/brands/{brand}', [AdminBrandController::class, 'destroy']);

        // Produits + stock
        Route::get('/products', [AdminProductController::class, 'index']);
        Route::post('/products', [AdminProductController::class, 'store']);
        Route::get('/products/{product}', [AdminProductController::class, 'show']);
        Route::put('/products/{product}', [AdminProductController::class, 'update']);
        Route::patch('/products/{product}/stock', [AdminProductController::class, 'updateStock']);
        Route::delete('/products/{product}', [AdminProductController::class, 'destroy']);
        Route::post('/products/{id}/restore', [AdminProductController::class, 'restore']);

        // Photos produit
        Route::post('/products/{product}/images', [AdminProductImageController::class, 'store']);
        Route::put('/products/{product}/images/reorder', [AdminProductImageController::class, 'reorder']);
        Route::delete('/products/{product}/images/{image}', [AdminProductImageController::class, 'destroy']);
    });
});
'@

Write-Fichier 'backend/tests/Feature/Catalog/AdminCatalogTest.php' @'
<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AdminCatalogTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    private Category $category;

    private Brand $brand;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200'], 'app.url' => 'http://localhost:8000']);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);

        $this->admin = User::factory()->admin()->create();
        $this->category = Category::query()->create(['name' => 'Composants', 'slug' => 'composants']);
        $this->brand = Brand::query()->create(['name' => 'Kyron', 'slug' => 'kyron']);
    }

    private function payload(array $extra = []): array
    {
        return array_merge([
            'category_id' => $this->category->id,
            'brand_id' => $this->brand->id,
            'name' => 'Processeur Kyron R7',
            'sku' => 'ITT-CPU-01',
            'price' => 189000,
            'compare_at_price' => 205000,
            'stock' => 10,
            'specs' => ['Cœurs' => '8', 'Socket' => 'AM5'],
        ], $extra);
    }

    public function test_un_client_ne_peut_pas_creer_de_produit(): void
    {
        $client = User::factory()->create();

        $this->actingAs($client, 'web')->postJson('/api/v1/admin/products', $this->payload())
            ->assertForbidden();
    }

    public function test_admin_cree_un_produit_avec_slug_genere(): void
    {
        $this->actingAs($this->admin, 'web')->postJson('/api/v1/admin/products', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.slug', 'processeur-kyron-r7')
            ->assertJsonPath('data.discount_percent', 8);

        $this->assertDatabaseHas('products', ['sku' => 'ITT-CPU-01', 'slug' => 'processeur-kyron-r7']);
        $this->assertDatabaseHas('admin_logs', ['action' => 'product.created']);
    }

    public function test_slug_unique_en_cas_de_doublon_de_nom(): void
    {
        $this->actingAs($this->admin, 'web');
        $this->postJson('/api/v1/admin/products', $this->payload(['sku' => 'A']))->assertCreated();
        $this->postJson('/api/v1/admin/products', $this->payload(['sku' => 'B']))
            ->assertCreated()
            ->assertJsonPath('data.slug', 'processeur-kyron-r7-2');
    }

    public function test_prix_barre_doit_etre_superieur_au_prix(): void
    {
        $this->actingAs($this->admin, 'web')
            ->postJson('/api/v1/admin/products', $this->payload(['compare_at_price' => 100000]))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['compare_at_price']);
    }

    public function test_sku_unique(): void
    {
        $this->actingAs($this->admin, 'web');
        $this->postJson('/api/v1/admin/products', $this->payload())->assertCreated();
        $this->postJson('/api/v1/admin/products', $this->payload(['name' => 'Autre']))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['sku']);
    }

    public function test_mise_a_jour_du_stock(): void
    {
        $product = Product::query()->create($this->payload() + ['slug' => 'p1']);

        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/products/{$product->id}/stock", ['stock' => 3, 'low_stock_threshold' => 5])
            ->assertOk()
            ->assertJsonPath('data.stock', 3)
            ->assertJsonPath('data.low_stock', true);
    }

    public function test_suppression_douce_puis_restauration(): void
    {
        $product = Product::query()->create($this->payload() + ['slug' => 'p2']);
        $this->actingAs($this->admin, 'web');

        $this->deleteJson("/api/v1/admin/products/{$product->id}")->assertOk();
        $this->assertSoftDeleted('products', ['id' => $product->id]);

        $this->postJson("/api/v1/admin/products/{$product->id}/restore")->assertOk();
        $this->assertDatabaseHas('products', ['id' => $product->id, 'deleted_at' => null]);
    }

    public function test_liste_admin_inclut_les_produits_inactifs(): void
    {
        Product::query()->create($this->payload(['sku' => 'X', 'is_active' => false]) + ['slug' => 'inactif']);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/products?active=0')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1);
    }

    public function test_creation_et_suppression_de_categorie(): void
    {
        $this->actingAs($this->admin, 'web');

        $response = $this->postJson('/api/v1/admin/categories', ['name' => 'Réseau'])
            ->assertCreated()
            ->assertJsonPath('data.slug', 'reseau');

        $id = $response->json('data.id');
        $this->deleteJson("/api/v1/admin/categories/{$id}")->assertOk();
        $this->assertDatabaseMissing('categories', ['id' => $id]);
    }

    public function test_categorie_non_vide_non_supprimable(): void
    {
        Product::query()->create($this->payload() + ['slug' => 'p3']);

        $this->actingAs($this->admin, 'web')->deleteJson("/api/v1/admin/categories/{$this->category->id}")
            ->assertStatus(422);
    }

    public function test_upload_photo_genere_trois_tailles_webp(): void
    {
        Storage::fake('public');
        $product = Product::query()->create($this->payload() + ['slug' => 'p4']);

        $file = UploadedFile::fake()->image('photo.jpg', 1200, 1200);

        $this->actingAs($this->admin, 'web')
            ->postJson("/api/v1/admin/products/{$product->id}/images", ['image' => $file])
            ->assertCreated()
            ->assertJsonPath('data.position', 0)
            ->assertJsonStructure(['data' => ['url_small', 'url_medium', 'url_large']]);

        $this->assertCount(3, Storage::disk('public')->allFiles('products/'.$product->id));
    }

    public function test_upload_refuse_une_image_trop_petite(): void
    {
        Storage::fake('public');
        $product = Product::query()->create($this->payload() + ['slug' => 'p5']);

        $this->actingAs($this->admin, 'web')
            ->postJson("/api/v1/admin/products/{$product->id}/images", [
                'image' => UploadedFile::fake()->image('petite.jpg', 400, 400),
            ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['image']);
    }
}
'@

Write-Fichier 'backend/tests/Feature/Catalog/CatalogPublicTest.php' @'
<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CatalogPublicTest extends TestCase
{
    use RefreshDatabase;

    private Category $category;

    private Brand $brand;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Accept' => 'application/json']);

        $this->category = Category::query()->create(['name' => 'Ordinateurs portables', 'slug' => 'portables', 'position' => 1]);
        $this->brand = Brand::query()->create(['name' => 'Novatek', 'slug' => 'novatek']);
    }

    private function product(array $attrs = []): Product
    {
        static $n = 0;
        $n++;

        return Product::query()->create(array_merge([
            'category_id' => $this->category->id,
            'brand_id' => $this->brand->id,
            'name' => "Produit {$n}",
            'slug' => "produit-{$n}",
            'sku' => "ITT-TEST-{$n}",
            'price' => 100000,
            'stock' => 10,
            'is_active' => true,
        ], $attrs));
    }

    public function test_liste_des_categories_actives(): void
    {
        Category::query()->create(['name' => 'Inactive', 'slug' => 'inactive', 'is_active' => false]);

        $this->getJson('/api/v1/categories')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', 'portables');
    }

    public function test_liste_des_produits_paginee(): void
    {
        for ($i = 0; $i < 25; $i++) {
            $this->product();
        }

        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonCount(20, 'data.items')
            ->assertJsonPath('data.pagination.total', 25)
            ->assertJsonPath('data.pagination.last_page', 2);
    }

    public function test_les_produits_inactifs_sont_masques(): void
    {
        $this->product(['is_active' => true]);
        $this->product(['is_active' => false]);

        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1);
    }

    public function test_filtre_par_prix_et_tri(): void
    {
        $this->product(['name' => 'Cher', 'slug' => 'cher', 'sku' => 'C1', 'price' => 500000]);
        $this->product(['name' => 'Pas cher', 'slug' => 'pas-cher', 'sku' => 'C2', 'price' => 50000]);

        $this->getJson('/api/v1/products?price_min=100000')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1)
            ->assertJsonPath('data.items.0.name', 'Cher');

        $this->getJson('/api/v1/products?sort=prix_asc')
            ->assertOk()
            ->assertJsonPath('data.items.0.price', 50000);
    }

    public function test_recherche_par_nom(): void
    {
        $this->product(['name' => 'Clavier mécanique', 'slug' => 'clavier', 'sku' => 'K1']);
        $this->product(['name' => 'Souris', 'slug' => 'souris', 'sku' => 'S1']);

        $this->getJson('/api/v1/products?q=clavier')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1)
            ->assertJsonPath('data.items.0.name', 'Clavier mécanique');
    }

    public function test_fiche_produit_par_slug(): void
    {
        $this->product(['name' => 'Novatek Air 14', 'slug' => 'novatek-air-14', 'sku' => 'A14', 'compare_at_price' => 120000]);

        $this->getJson('/api/v1/products/novatek-air-14')
            ->assertOk()
            ->assertJsonPath('data.slug', 'novatek-air-14')
            ->assertJsonPath('data.discount_percent', 17)
            ->assertJsonStructure(['data' => ['specs', 'category' => ['slug'], 'brand' => ['name'], 'images']]);
    }

    public function test_fiche_produit_inactif_renvoie_404(): void
    {
        $this->product(['slug' => 'cache', 'sku' => 'H1', 'is_active' => false]);

        $this->getJson('/api/v1/products/cache')->assertNotFound();
    }
}
'@

# --- Enregistrement du CatalogServiceProvider ------------------------
Titre "Enregistrement du service provider"
$providers = Join-Path $Root 'backend\bootstrap\providers.php'
$contenu = [System.IO.File]::ReadAllText($providers)
if ($contenu -notmatch 'CatalogServiceProvider') {
    $contenu = $contenu -replace '(App\\Providers\\AppServiceProvider::class,)', "`$1`n    App\Providers\CatalogServiceProvider::class,"
    [System.IO.File]::WriteAllText($providers, $contenu, (New-Object System.Text.UTF8Encoding($false)))
    Info "CatalogServiceProvider ajoute a bootstrap/providers.php"
} else {
    Info "CatalogServiceProvider deja enregistre"
}

# --- Lien symbolique du stockage public (photos) ---------------------
docker compose run --rm --no-deps backend php artisan storage:link 2>$null

# =====================================================================
Titre "Rechargement des services"
# =====================================================================
docker compose up -d
Check "docker compose up"
docker compose exec -T backend php artisan optimize:clear
docker compose restart queue scheduler

# =====================================================================
Titre "Tests back-end (catalogue)"
# =====================================================================
docker compose exec -T backend php artisan test --filter=Catalog
$testsBack = ($LASTEXITCODE -eq 0)

# =====================================================================
Titre "Commit"
# =====================================================================
git add -A
git commit -q -m "feat: back-end catalogue et gestion admin (produits, categories, photos, stock) (J3)"
Info "Commit cree sur feature/catalogue"

if ($testsBack) {
    git checkout -q develop
    git merge -q --no-ff feature/catalogue -m "Merge feature/catalogue dans develop"
    Info "Fusionne dans develop (tests OK)."
} else {
    Alerte "Les tests catalogue ont echoue : la branche n'est PAS fusionnee. Envoyez les erreurs ci-dessus."
}

Write-Host ""
Write-Host "  J3 (back-end) termine. A tester :" -ForegroundColor Green
Write-Host "  Categories : http://localhost:8000/api/v1/categories" -ForegroundColor Green
Write-Host "  Produits   : http://localhost:8000/api/v1/products?sort=prix_asc" -ForegroundColor Green
Write-Host "  Recherche  : http://localhost:8000/api/v1/products?q=clavier" -ForegroundColor Green
Write-Host "  Fiche      : http://localhost:8000/api/v1/products/novatek-air-14" -ForegroundColor Green
Write-Host "  (L'espace admin, les ecrans de gestion Angular, arrivent au script suivant.)" -ForegroundColor Green
