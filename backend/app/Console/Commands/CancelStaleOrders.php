<?php

namespace App\Console\Commands;

use App\Enums\OrderStatus;
use App\Models\Order;
use App\Models\Product;
use App\Support\AdminLogger;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

/**
 * Annule les commandes non payées après 30 minutes et libère le stock
 * (cahier des charges, section 15.5).
 */
class CancelStaleOrders extends Command
{
    protected $signature = 'orders:cancel-stale {--minutes=30}';

    protected $description = 'Annule les commandes en attente trop anciennes et libère le stock';

    public function handle(): int
    {
        $minutes = (int) $this->option('minutes');
        $limit = now()->subMinutes($minutes);

        $orders = Order::where('status', OrderStatus::EnAttente->value)
            ->where('created_at', '<', $limit)
            ->with('items')
            ->get();

        foreach ($orders as $order) {
            DB::transaction(function () use ($order) {
                // Transition atomique : n'annule que si toujours en attente
                if (! $order->transitionTo(OrderStatus::Annulee, [
                    'cancelled_at' => now(),
                    'cancel_reason' => 'Non payée après le délai imparti',
                ])) {
                    return;
                }
                foreach ($order->items as $item) {
                    Product::whereKey($item->product_id)->increment('stock', $item->quantity);
                }
                AdminLogger::log(null, 'order.auto_cancelled', $order);
            });
        }

        $this->info($orders->count().' commande(s) traitée(s).');

        return self::SUCCESS;
    }
}
