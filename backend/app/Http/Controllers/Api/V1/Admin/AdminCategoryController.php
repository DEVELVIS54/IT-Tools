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
