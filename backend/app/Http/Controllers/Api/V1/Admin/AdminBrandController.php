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
