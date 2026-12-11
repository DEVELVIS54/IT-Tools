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
