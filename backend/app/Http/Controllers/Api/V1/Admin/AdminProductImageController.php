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
