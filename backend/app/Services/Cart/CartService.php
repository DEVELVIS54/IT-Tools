<?php

namespace App\Services\Cart;

use App\Models\Cart;
use App\Models\Product;
use App\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Throwable;

/**
 * Résout et manipule le panier : panier du client connecté, ou panier invité
 * identifié par un cookie « cart_token » (cahier des charges, section 12).
 */
class CartService
{
    public const COOKIE = 'cart_token';

    public const COOKIE_DAYS = 30;

    /** @var string|null jeton à poser en cookie si un panier invité vient d'être créé */
    private ?string $newGuestToken = null;

    /** Panier de la requête, créé en base s'il n'existe pas encore. */
    public function resolve(Request $request): Cart
    {
        $cart = $this->find($request);

        if (! $cart->exists) {
            $this->newGuestToken = (string) Str::uuid();
            $cart->fill(['guest_token' => $this->newGuestToken])->save();
        }

        return $cart;
    }

    /**
     * Panier de la requête, SANS rien écrire pour un invité inconnu : une simple
     * visite ne doit pas créer de ligne (un script remplirait la base).
     */
    public function find(Request $request): Cart
    {
        if ($user = $request->user()) {
            return Cart::firstOrCreate(['user_id' => $user->id]);
        }

        $token = $request->cookie(self::COOKIE);
        if (Str::isUuid($token)) {
            $cart = Cart::where('guest_token', $token)->first();
            if ($cart) {
                return $cart;
            }
        }

        return (new Cart)->setRelation('items', new Collection);
    }

    public function newGuestToken(): ?string
    {
        return $this->newGuestToken;
    }

    /** Ajoute un produit (ou augmente la quantité), en respectant le stock. */
    public function addItem(Cart $cart, Product $product, int $quantity): void
    {
        $item = $cart->items()->where('product_id', $product->id)->first();
        $desired = ($item?->quantity ?? 0) + $quantity;
        $desired = max(1, min($desired, $product->stock));

        $cart->items()->updateOrCreate(
            ['product_id' => $product->id],
            ['quantity' => $desired],
        );
        $cart->touch();
    }

    public function updateItem(Cart $cart, Product $product, int $quantity): void
    {
        if ($quantity <= 0) {
            $cart->items()->where('product_id', $product->id)->delete();
        } else {
            $cart->items()->updateOrCreate(
                ['product_id' => $product->id],
                ['quantity' => min($quantity, max(1, $product->stock))],
            );
        }
        $cart->touch();
    }

    public function removeItem(Cart $cart, int $productId): void
    {
        $cart->items()->where('product_id', $productId)->delete();
        $cart->touch();
    }

    public function clear(Cart $cart): void
    {
        $cart->items()->delete();
        $cart->touch();
    }

    /**
     * Reprend le panier invité du navigateur dans celui du client qui vient de se
     * connecter ou de s'inscrire. Les quantités s'ajoutent, dans la limite du stock.
     *
     * @return bool vrai si le cookie du panier invité peut être effacé
     */
    public function mergeGuest(Request $request, User $user): bool
    {
        $token = $request->cookie(self::COOKIE);
        if (! Str::isUuid($token)) {
            return false;
        }

        try {
            DB::transaction(function () use ($token, $user): void {
                // Verrou : deux connexions simultanées ne reprennent pas le panier deux fois
                $guest = Cart::where('guest_token', $token)->lockForUpdate()->first();
                if (! $guest) {
                    return;
                }
                $userCart = Cart::firstOrCreate(['user_id' => $user->id]);

                foreach ($guest->items()->with('product')->get() as $item) {
                    if ($item->product?->is_active) {
                        $this->addItem($userCart, $item->product, $item->quantity);
                    }
                }
                $guest->delete();
            });
        } catch (Throwable $e) {
            report($e); // un souci de panier ne doit jamais empêcher la connexion

            return false;
        }

        return true;
    }
}
