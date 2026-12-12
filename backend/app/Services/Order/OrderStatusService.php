<?php

namespace App\Services\Order;

use App\Enums\OrderStatus;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Notifications\OrderStatusNotification;
use App\Support\AdminLogger;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/** Changement de statut d'une commande par l'admin (transitions + e-mails + stock). */
class OrderStatusService
{
    /**
     * @throws RuntimeException si la transition n'est pas autorisée
     */
    public function change(Order $order, OrderStatus $target, ?User $admin, ?string $reason = null): Order
    {
        if (! $order->status->canTransitionTo($target)) {
            throw new RuntimeException("Passage de « {$order->status->label()} » à « {$target->label()} » non autorisé.");
        }

        DB::transaction(function () use ($order, $target, $reason) {
            $extra = match ($target) {
                OrderStatus::Expediee => ['shipped_at' => now()],
                OrderStatus::Livree => ['delivered_at' => now()],
                OrderStatus::Annulee => ['cancelled_at' => now(), 'cancel_reason' => $reason],
                default => [],
            };

            if (! $order->transitionTo($target, $extra)) {
                throw new RuntimeException('La commande a changé entre-temps, réessayez.');
            }

            // Annulation : on remet les quantités en stock
            if ($target === OrderStatus::Annulee) {
                foreach ($order->items as $item) {
                    Product::whereKey($item->product_id)->increment('stock', $item->quantity);
                }
            }
        });

        AdminLogger::log($admin, 'order.status_changed', $order, ['status' => $target->value]);
        $order->user->notify(new OrderStatusNotification($order->refresh(), $target));

        return $order;
    }
}
