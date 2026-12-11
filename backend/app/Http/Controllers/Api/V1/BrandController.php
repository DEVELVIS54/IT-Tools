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
