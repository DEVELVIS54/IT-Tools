<?php

namespace App\Models;

use App\Enums\OrderStatus;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Support\Str;

class Order extends Model
{
    protected $fillable = [
        'reference',
        'user_id',
        'status',
        'subtotal',
        'discount',
        'shipping_fee',
        'total',
        'promo_code_id',
        'shipping_address',
        'cancel_reason',
        'paid_at',
        'shipped_at',
        'delivered_at',
        'cancelled_at',
    ];

    protected function casts(): array
    {
        return [
            'status' => OrderStatus::class,
            'subtotal' => 'integer',
            'discount' => 'integer',
            'shipping_fee' => 'integer',
            'total' => 'integer',
            'shipping_address' => 'array',
            'paid_at' => 'datetime',
            'shipped_at' => 'datetime',
            'delivered_at' => 'datetime',
            'cancelled_at' => 'datetime',
        ];
    }

    public static function generateReference(): string
    {
        return 'ITT-'.now()->format('ymd').'-'.Str::upper(Str::random(6));
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function payment(): HasOne
    {
        return $this->hasOne(Payment::class);
    }

    public function promoCode(): BelongsTo
    {
        return $this->belongsTo(PromoCode::class);
    }

    /**
     * Change le statut seulement depuis le statut attendu (idempotent).
     * UPDATE orders SET status = ? WHERE id = ? AND status = ?
     */
    public function transitionTo(OrderStatus $target, array $extra = []): bool
    {
        if (! $this->status->canTransitionTo($target)) {
            return false;
        }

        $affected = static::query()
            ->whereKey($this->getKey())
            ->where('status', $this->status->value)
            ->update(array_merge(['status' => $target->value, 'updated_at' => now()], $extra));

        if ($affected === 1) {
            $this->refresh();

            return true;
        }

        return false;
    }
}
