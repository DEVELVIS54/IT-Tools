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
