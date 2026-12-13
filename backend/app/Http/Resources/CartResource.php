<?php

namespace App\Http\Resources;

use App\Models\Cart;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Cart
 */
class CartResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $items = $this->items;
        $subtotal = $items->sum(fn ($item) => $item->quantity * ($item->product->price ?? 0));

        return [
            'id' => $this->id,
            'items' => CartItemResource::collection($items),
            'count' => $items->sum('quantity'),
            'subtotal' => $subtotal,
        ];
    }
}
