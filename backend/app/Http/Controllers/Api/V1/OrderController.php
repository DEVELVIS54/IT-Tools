<?php

namespace App\Http\Controllers\Api\V1;

use App\Exceptions\StockException;
use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\CheckoutRequest;
use App\Http\Resources\OrderResource;
use App\Models\IdempotencyKey;
use App\Models\Order;
use App\Services\Cart\CartService;
use App\Services\Order\OrderService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Str;
use Illuminate\Http\Request;
use RuntimeException;

class OrderController extends Controller
{
    public function __construct(
        private readonly OrderService $orders,
        private readonly CartService $carts,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $orders = $request->user()->orders()->with('payment')->latest()->paginate(10);

        return ApiResponse::success([
            'items' => OrderResource::collection($orders->items()),
            'pagination' => [
                'current_page' => $orders->currentPage(),
                'last_page' => $orders->lastPage(),
                'total' => $orders->total(),
            ],
        ]);
    }

    public function show(Request $request, Order $order): JsonResponse
    {
        abort_unless($order->user_id === $request->user()->id, 403, 'Cette commande ne vous appartient pas.');

        return ApiResponse::success(new OrderResource($order->load(['items', 'payment'])));
    }

    /** Vérifie un code promo sur le panier courant. */
    public function checkPromo(Request $request): JsonResponse
    {
        $code = (string) $request->input('code', '');
        $cart = $this->carts->resolve($request)->load('items.product');
        $subtotal = $cart->items->sum(fn ($i) => $i->quantity * ($i->product->price ?? 0));

        $promo = $this->orders->findPromo($code);
        if (! $promo || ! $promo->isUsableFor($subtotal)) {
            return ApiResponse::error('Code promo invalide ou non applicable.', ['code' => ['Code invalide.']], 422);
        }

        return ApiResponse::success([
            'code' => $promo->code,
            'discount' => $promo->discountFor($subtotal),
        ], 'Code promo appliqué.');
    }

    /**
     * Passe la commande à partir du panier.
     * Idempotent : l'en-tête Idempotency-Key évite une double commande (double clic, réseau).
     */
    public function store(CheckoutRequest $request): JsonResponse
    {
        $user = $request->user();

        // Une commande réserve du stock : pas de commande depuis un compte jetable
        abort_unless($user->hasVerifiedEmail(), 403, 'Confirmez votre adresse e-mail avant de commander (Mon compte > Profil > Renvoyer l\'e-mail).');

        $key = $request->header('Idempotency-Key');
        $hash = hash('sha256', $request->getContent() ?: '{}');

        // La clé est stockée dans une colonne UUID (PostgreSQL refuse tout autre format)
        if ($key && ! Str::isUuid($key)) {
            return ApiResponse::error('L\'en-tête Idempotency-Key doit être un UUID.', null, 422);
        }

        // Rejoue la réponse si la même clé a déjà servi
        if ($key) {
            $existing = IdempotencyKey::valid()->where('key', $key)->where('user_id', $user->id)->first();
            if ($existing) {
                if ($existing->request_hash !== $hash) {
                    return ApiResponse::error('Cette clé a déjà été utilisée avec un contenu différent.', null, 422);
                }

                return response()->json(json_decode($existing->response_body, true), $existing->response_status);
            }
        }

        $cart = $this->carts->resolve($request);
        $shipping = $this->orders->resolveShipping($user, $request->integer('address_id') ?: null, $request->input('address'));
        $promo = $this->orders->findPromo($request->input('promo_code'));

        try {
            $order = $this->orders->createFromCart($user, $cart, $shipping, $promo);

            // Adresse saisie au moment de commander : on la garde dans le carnet
            // (et le numero dans le profil s'il est vide) pour ne pas la retaper.
            if (! $request->integer('address_id') && $request->boolean('save_address', true)) {
                $this->orders->rememberAddress($user, $shipping);
            }
        } catch (StockException $e) {
            return ApiResponse::error($e->getMessage(), null, 409);
        } catch (RuntimeException $e) {
            return ApiResponse::error($e->getMessage(), null, 422);
        }

        $payload = ApiResponse::success(
            new OrderResource($order),
            'Commande créée. Procédez au paiement.',
            201
        );

        // Mémorise la réponse pour cette clé (24 h)
        if ($key) {
            IdempotencyKey::create([
                'key' => $key,
                'user_id' => $user->id,
                'route' => 'orders.store',
                'request_hash' => $hash,
                'response_status' => 201,
                'response_body' => $payload->getContent(),
                'expires_at' => now()->addDay(),
            ]);
        }

        return $payload;
    }
}
