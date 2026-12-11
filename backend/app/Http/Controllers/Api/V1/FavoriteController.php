<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductListResource;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Favoris du client connecté (cahier des charges, fonctionnalité client n°10). */
class FavoriteController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $products = $request->user()
            ->favorites()
            ->active()
            ->with(['brand', 'category', 'mainImage'])
            ->orderByDesc('favorites.created_at')
            ->get();

        return ApiResponse::success(ProductListResource::collection($products));
    }

    /** Identifiants des produits en favori (pour cocher les cœurs dans les listes). */
    public function ids(Request $request): JsonResponse
    {
        return ApiResponse::success($request->user()->favorites()->pluck('products.id'));
    }

    public function store(Request $request, Product $product): JsonResponse
    {
        $request->user()->favorites()->syncWithoutDetaching([$product->id]);

        return ApiResponse::success(['product_id' => $product->id], 'Ajouté aux favoris.', 201);
    }

    public function destroy(Request $request, Product $product): JsonResponse
    {
        $request->user()->favorites()->detach($product->id);

        return ApiResponse::success(null, 'Retiré des favoris.');
    }
}
