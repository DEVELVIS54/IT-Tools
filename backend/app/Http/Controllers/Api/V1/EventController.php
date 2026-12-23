<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\NavigationEventType;
use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\TrackEventRequest;
use App\Models\NavigationEvent;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Str;

/**
 * Enregistre les événements de navigation dans MongoDB pour les
 * recommandations (cahier des charges, section 12). Aucune donnée personnelle.
 */
class EventController extends Controller
{
    public const COOKIE = 'itt_visitor';

    public function track(TrackEventRequest $request): JsonResponse
    {
        $data = $request->validated();
        $cookie = $request->cookie(self::COOKIE);
        // Cookie modifiable par le client : on n'enregistre qu'un vrai UUID
        $connu = Str::isUuid($cookie);
        $visitor = $connu ? $cookie : (string) Str::uuid();

        // Pour une vue produit, on retrouve la catégorie et la marque
        if ($data['type'] === NavigationEventType::ViewProduct->value && ! empty($data['product_id'])) {
            $product = Product::find($data['product_id']);
            $data['category_id'] = $product?->category_id;
            $data['brand_id'] = $product?->brand_id;
        }

        rescue(fn () => NavigationEvent::create([
            ...$data,
            'visitor_id' => $visitor,
            'user_id' => $request->user()?->id,
        ]), null, false);

        $response = ApiResponse::success(null, null, 202);

        if (! $connu) {
            // Cookie visiteur : 1 an (Secure : suit SESSION_SECURE_COOKIE)
            $response->cookie(self::COOKIE, $visitor, 60 * 24 * 365, '/', null, null, true, false, 'lax');
        }

        return $response;
    }
}
