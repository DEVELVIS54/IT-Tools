<?php

namespace App\Http\Resources;

use App\Models\CartItem;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin CartItem
 */
class CartItemResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $product = $this->product;

        return [
            'product_id' => $this->product_id,
            'name' => $product?->name,
            'slug' => $product?->slug,
            'price' => $product?->price,
            'quantity' => $this->quantity,
            'line_total' => $this->quantity * ($product?->price ?? 0),
            'stock' => $product?->stock,
            'in_stock' => (bool) ($product?->isInStock()),
            'image' => $product?->mainImage?->url_small,
        ];
    }
}
