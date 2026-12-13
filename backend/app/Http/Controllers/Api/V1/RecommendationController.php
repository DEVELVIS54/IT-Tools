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
