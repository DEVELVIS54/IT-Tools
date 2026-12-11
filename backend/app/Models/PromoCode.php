<?php

namespace App\Models;

use App\Enums\PromoType;
use Illuminate\Database\Eloquent\Model;

class PromoCode extends Model
{
    protected $fillable = [
        'code', 'type', 'value', 'min_order_amount', 'max_uses', 'starts_at', 'ends_at', 'is_active',
    ];

    protected function casts(): array
    {
        return [
            'type' => PromoType::class,
            'value' => 'integer',
            'min_order_amount' => 'integer',
            'max_uses' => 'integer',
            'used_count' => 'integer',
            'starts_at' => 'datetime',
            'ends_at' => 'datetime',
            'is_active' => 'boolean',
        ];
    }

    public function isUsableFor(int $subtotal): bool
    {
        $now = now();

        return $this->is_active
            && $subtotal >= $this->min_order_amount
            && ($this->starts_at === null || $this->starts_at <= $now)
            && ($this->ends_at === null || $this->ends_at >= $now)
            && ($this->max_uses === null || $this->used_count < $this->max_uses);
    }

    public function discountFor(int $subtotal): int
    {
        $discount = $this->type === PromoType::Percent
            ? intdiv($subtotal * $this->value, 100)
            : $this->value;

        return min($discount, $subtotal);
    }
}
