<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\CartItemRequest;
use App\Http\Resources\CartResource;
use App\Models\Product;
use App\Services\Cart\CartService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CartController extends Controller
{
    public function __construct(private readonly CartService $carts) {}

    public function show(Request $request): JsonResponse
    {
        $cart = $this->carts->resolve($request);

        return $this->respond($cart->load('items.product.mainImage'));
    }

    public function add(CartItemRequest $request): JsonResponse
    {
        $cart = $this->carts->resolve($request);
        $product = Product::active()->findOrFail($request->integer('product_id'));
        $this->carts->addItem($cart, $product, $request->integer('quantity'));

        return $this->respond($cart->load('items.product.mainImage'), 'Produit ajouté au panier.');
    }

    public function update(Request $request, int $product): JsonResponse
    {
        $validated = $request->validate(['quantity' => ['required', 'integer', 'min:0', 'max:99']]);
        $cart = $this->carts->resolve($request);
        $target = Product::findOrFail($product);
        $this->carts->updateItem($cart, $target, (int) $validated['quantity']);

        return $this->respond($cart->load('items.product.mainImage'));
    }

    public function remove(Request $request, int $product): JsonResponse
    {
        $cart = $this->carts->resolve($request);
        $this->carts->removeItem($cart, $product);

        return $this->respond($cart->load('items.product.mainImage'));
    }

    public function clear(Request $request): JsonResponse
    {
        $cart = $this->carts->resolve($request);
        $this->carts->clear($cart);

        return $this->respond($cart->load('items.product.mainImage'), 'Panier vidé.');
    }

    /** Pose le cookie du panier invité si un nouveau vient d'être créé. */
    private function respond($cart, ?string $message = null): JsonResponse
    {
        $response = ApiResponse::success(new CartResource($cart), $message);

        if ($token = $this->carts->newGuestToken()) {
            $response->cookie(CartService::COOKIE, $token, 60 * 24 * 30, '/', null, false, true, false, 'lax');
        }

        return $response;
    }
}
