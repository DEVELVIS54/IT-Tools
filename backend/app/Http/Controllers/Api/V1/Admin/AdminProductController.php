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
