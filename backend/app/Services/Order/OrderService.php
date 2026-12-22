<?php

namespace App\Services\Order;

use App\Exceptions\StockException;
use App\Models\Address;
use App\Models\Cart;
use App\Models\Order;
use App\Models\PromoCode;
use App\Models\Setting;
use App\Models\User;
use App\Notifications\OrderConfirmedNotification;
use App\Enums\OrderStatus;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * Création de commande (cahier des charges, section 15.3) :
 * tout dans UNE transaction, verrou de stock, prix copiés, stock décrémenté.
 */
class OrderService
{
    /** Une commande impayée réserve du stock 30 min : on en limite le nombre par client. */
    public const MAX_PENDING_ORDERS = 3;

    /**
     * @throws StockException|RuntimeException
     */
    public function createFromCart(User $user, Cart $cart, array $shippingSnapshot, ?PromoCode $promo): Order
    {
        $cart->loadMissing('items');
        if ($cart->items->isEmpty()) {
            throw new RuntimeException('Votre panier est vide.');
        }

        $productIds = $cart->items->pluck('product_id')->all();
        $shippingFee = (int) Setting::get('shipping.fee', 1500);
        $freeThreshold = (int) Setting::get('shipping.free_threshold', 0);

        $order = DB::transaction(function () use ($user, $cart, $productIds, $shippingSnapshot, $promo, $shippingFee, $freeThreshold) {
            // Verrou sur le client : des requêtes simultanées ne contournent pas la limite
            User::whereKey($user->id)->lockForUpdate()->first();
            if ($user->orders()->where('status', OrderStatus::EnAttente)->count() >= self::MAX_PENDING_ORDERS) {
                throw new RuntimeException('Vous avez déjà '.self::MAX_PENDING_ORDERS.' commandes en attente de paiement. Payez-les, ou réessayez après leur annulation automatique (30 minutes).');
            }

            // Verrou : empêche deux clients d'acheter le dernier exemplaire en même temps
            $products = \App\Models\Product::whereIn('id', $productIds)->lockForUpdate()->get()->keyBy('id');

            $subtotal = 0;
            $lines = [];
            foreach ($cart->items as $item) {
                $product = $products->get($item->product_id);
                if (! $product || ! $product->is_active) {
                    throw new RuntimeException('Un produit du panier n\'est plus disponible.');
                }
                if ($product->stock < $item->quantity) {
                    throw new StockException($product->name);
                }
                $lineTotal = $product->price * $item->quantity;
                $subtotal += $lineTotal;
                $lines[] = [
                    'product_id' => $product->id,
                    'product_name' => $product->name,
                    'product_sku' => $product->sku,
                    'unit_price' => $product->price,
                    'quantity' => $item->quantity,
                    'line_total' => $lineTotal,
                ];
            }

            // Remise éventuelle
            $discount = 0;
            if ($promo && $promo->isUsableFor($subtotal)) {
                $discount = $promo->discountFor($subtotal);
            }

            $shipping = ($freeThreshold > 0 && $subtotal >= $freeThreshold) ? 0 : $shippingFee;
            $total = max(0, $subtotal - $discount) + $shipping;

            $order = Order::create([
                'reference' => Order::generateReference(),
                'user_id' => $user->id,
                'status' => OrderStatus::EnAttente,
                'subtotal' => $subtotal,
                'discount' => $discount,
                'shipping_fee' => $shipping,
                'total' => $total,
                'promo_code_id' => $discount > 0 ? $promo?->id : null,
                'shipping_address' => $shippingSnapshot,
            ]);

            $order->items()->createMany($lines);

            // Décrément du stock et comptage des ventes
            foreach ($cart->items as $item) {
                $products->get($item->product_id)->decrement('stock', $item->quantity);
            }

            if ($discount > 0 && $promo) {
                $promo->increment('used_count');
            }

            // Vide le panier
            $cart->items()->delete();

            return $order->load('items');
        });

        // E-mail de confirmation de commande (file d'attente)
        $user->notify(new OrderConfirmedNotification($order));

        return $order;
    }

    /** Résout l'adresse de livraison en une copie figée (snapshot). */
    public function resolveShipping(User $user, ?int $addressId, ?array $inline): array
    {
        if ($addressId) {
            $address = $user->addresses()->findOrFail($addressId);

            return $address->toSnapshot();
        }

        /** @var array $inline */
        return collect($inline)->only(['label', 'full_name', 'phone', 'city', 'district', 'street', 'details'])->all();
    }

    /** Enregistre une adresse saisie a la volee dans le carnet du client (sans doublon). */
    public function rememberAddress(User $user, array $snapshot): void
    {
        $exists = $user->addresses()
            ->where('full_name', $snapshot['full_name'] ?? '')
            ->where('phone', $snapshot['phone'] ?? '')
            ->where('city', $snapshot['city'] ?? '')
            ->exists();

        if (! $exists) {
            $first = $user->addresses()->doesntExist();
            $user->addresses()->create($snapshot + ['is_default' => $first]);
        }

        if (blank($user->phone) && filled($snapshot['phone'] ?? null)) {
            $user->forceFill(['phone' => $snapshot['phone']])->save();
        }
    }

    public function findPromo(?string $code): ?PromoCode
    {
        if (! $code) {
            return null;
        }

        return PromoCode::where('code', mb_strtoupper(trim($code)))->first();
    }
}
