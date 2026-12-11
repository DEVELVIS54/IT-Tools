<?php

namespace App\Models;

use MongoDB\Laravel\Eloquent\Model;

/**
 * Événement de navigation (MongoDB). Ne contient que des identifiants, aucune donnée personnelle.
 * Supprimé automatiquement après 6 mois (index TTL sur created_at).
 */
class NavigationEvent extends Model
{
    public const UPDATED_AT = null;

    protected $connection = 'mongodb';

    protected $table = 'navigation_events';

    protected $fillable = [
        'visitor_id',   // UUID du cookie itt_visitor
        'user_id',      // rattaché à la connexion
        'type',         // view_product, view_category, search, add_to_cart
        'product_id',
        'category_id',
        'brand_id',
        'query',
    ];

    protected function casts(): array
    {
        return [
            'user_id' => 'integer',
            'product_id' => 'integer',
            'category_id' => 'integer',
            'brand_id' => 'integer',
        ];
    }
}
