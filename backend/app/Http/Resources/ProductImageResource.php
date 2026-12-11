<?php

namespace App\Http\Resources;

use App\Models\ProductImage;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin ProductImage
 */
class ProductImageResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'url_small' => $this->url_small,
            'url_medium' => $this->url_medium,
            'url_large' => $this->url_large,
            'alt' => $this->alt,
            'position' => $this->position,
        ];
    }
}
