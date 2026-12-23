<?php

namespace App\Services\Recommendation;

use App\Enums\OrderStatus;
use App\Models\Category;
use App\Models\NavigationEvent;
use App\Models\Product;
use App\Support\Like;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Recommandations (cahier des charges, section 12) :
 * - « Souvent achetes ensemble » : co-achats dans les commandes payees (MySQL)
 * - « Pour vous » : categories recemment consultees (MongoDB)
 */
class RecommendationService
{
    private const PAID = [
        OrderStatus::Payee->value,
        OrderStatus::Expediee->value,
        OrderStatus::Livree->value,
    ];

    public function frequentlyBoughtTogether(Product $product, int $limit = 4): \Illuminate\Support\Collection
    {
        $ids = DB::table('order_items as oi1')
            ->join('order_items as oi2', function ($join) {
                $join->on('oi1.order_id', '=', 'oi2.order_id')
                    ->whereColumn('oi2.product_id', '!=', 'oi1.product_id');
            })
            ->join('orders', 'orders.id', '=', 'oi1.order_id')
            ->where('oi1.product_id', $product->id)
            ->whereIn('orders.status', self::PAID)
            ->groupBy('oi2.product_id')
            ->orderByRaw('COUNT(*) DESC')
            ->limit($limit)
            ->pluck('oi2.product_id');

        $byId = Product::active()
            ->whereIn('id', $ids)
            ->with(['brand', 'category', 'mainImage'])
            ->get()
            ->keyBy('id');
        $products = collect($ids)->map(fn ($id) => $byId->get($id))->filter()->values();

        if ($products->count() < $limit) {
            $exclude = $products->pluck('id')->push($product->id)->all();
            $extra = Product::active()
                ->where('category_id', $product->category_id)
                ->whereNotIn('id', $exclude)
                ->with(['brand', 'category', 'mainImage'])
                ->orderByDesc('is_featured')
                ->limit($limit - $products->count())
                ->get();
            $products = $products->merge($extra);
        }

        return $products;
    }

    public function personalized(?int $userId, ?string $visitorId, int $limit = 8): Collection
    {
        $categoryIds = [];
        $viewedProductIds = [];

        $query = NavigationEvent::query();
        $hasFilter = true;
        if ($userId && $visitorId) {
            $query->where(function ($q) use ($userId, $visitorId) {
                $q->where('user_id', $userId)->orWhere('visitor_id', $visitorId);
            });
        } elseif ($userId) {
            $query->where('user_id', $userId);
        } elseif ($visitorId) {
            $query->where('visitor_id', $visitorId);
        } else {
            $hasFilter = false;
        }

        if ($hasFilter) {
            $events = rescue(fn () => $query->orderByDesc('created_at')->limit(50)->get(), collect(), false);
            $categoryIds = $events->pluck('category_id')->filter()->unique()->values()->all();
            $viewedProductIds = $events->pluck('product_id')->filter()->unique()->values()->all();
        }

        $products = Product::active()->with(['brand', 'category', 'mainImage']);

        if ($categoryIds !== []) {
            $products->whereIn('category_id', $categoryIds)->whereNotIn('id', $viewedProductIds);
        } else {
            $products->where('is_featured', true);
        }

        $result = $products->orderByDesc('is_featured')->latest()->limit($limit)->get();

        if ($result->isEmpty()) {
            $result = Product::active()
                ->with(['brand', 'category', 'mainImage'])
                ->orderByDesc('is_featured')
                ->latest()
                ->limit($limit)
                ->get();
        }

        return $result;
    }

    public function searchSuggestions(string $term, int $limit = 6): array
    {
        $term = trim($term);
        if (mb_strlen($term) < 2) {
            return ['products' => [], 'categories' => []];
        }

        $products = Product::active()
            ->whereLike('name', Like::contains($term))
            ->limit($limit)
            ->get(['slug', 'name'])
            ->map(fn ($p) => ['slug' => $p->slug, 'name' => $p->name])
            ->all();

        $categories = Category::query()
            ->where('is_active', true)
            ->whereLike('name', Like::contains($term))
            ->limit(4)
            ->get(['slug', 'name'])
            ->map(fn ($c) => ['slug' => $c->slug, 'name' => $c->name])
            ->all();

        return ['products' => $products, 'categories' => $categories];
    }
}