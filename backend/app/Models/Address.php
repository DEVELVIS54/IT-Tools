<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Address extends Model
{
    protected $fillable = [
        'user_id', 'label', 'full_name', 'phone', 'city', 'district', 'street', 'details', 'is_default',
    ];

    protected function casts(): array
    {
        return ['is_default' => 'boolean'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** Copie figée stockée dans la commande. */
    public function toSnapshot(): array
    {
        return $this->only(['label', 'full_name', 'phone', 'city', 'district', 'street', 'details']);
    }
}
