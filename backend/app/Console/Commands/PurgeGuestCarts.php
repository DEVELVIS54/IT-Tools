<?php

namespace App\Console\Commands;

use App\Models\Cart;
use App\Services\Cart\CartService;
use Illuminate\Console\Command;

/**
 * Supprime les paniers invités abandonnés (leur cookie a expiré) et les paniers
 * invités vides, pour ne pas remplir la base gratuite. Les paniers des clients
 * connectés ne sont jamais touchés.
 */
class PurgeGuestCarts extends Command
{
    protected $signature = 'carts:purge-guests';

    protected $description = 'Supprime les paniers invités expirés ou vides';

    public function handle(): int
    {
        $count = Cart::query()
            ->whereNull('user_id')
            ->where(fn ($q) => $q
                ->where('updated_at', '<', now()->subDays(CartService::COOKIE_DAYS))
                ->orWhere(fn ($vide) => $vide->where('updated_at', '<', now()->subDay())->doesntHave('items')))
            ->delete();

        $this->info("{$count} panier(s) invité(s) supprimé(s).");

        return self::SUCCESS;
    }
}
