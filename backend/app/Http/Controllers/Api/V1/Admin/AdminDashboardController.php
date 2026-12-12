<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\OrderStatus;
use App\Enums\PaymentStatus;
use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;

class AdminDashboardController extends Controller
{
    private const PAID = [
        OrderStatus::Payee->value,
        OrderStatus::Expediee->value,
        OrderStatus::Livree->value,
    ];

    public function index(): JsonResponse
    {
        // Recalcul au plus une fois par minute (cahier 15.4)
        $data = Cache::remember('admin.dashboard', 60, fn () => [
            'today_sales' => $this->salesBetween(today(), now()),
            'month_sales' => $this->salesBetween(now()->startOfMonth(), now()),
            'pending_orders' => Order::where('status', OrderStatus::EnAttente->value)->count(),
            'out_of_stock' => Product::where('is_active', true)->where('stock', 0)->count(),
            'low_stock' => Product::where('is_active', true)->whereColumn('stock', '<=', 'low_stock_threshold')->where('stock', '>', 0)->count(),
            'failed_payments' => Payment::where('status', PaymentStatus::Declined->value)->count(),
            'sales_chart' => $this->salesChart(),
            'top_products' => $this->topProducts(),
            'recent_orders' => $this->recentOrders(),
        ]);

        return ApiResponse::success($data);
    }

    private function salesBetween(Carbon $from, Carbon $to): int
    {
        return (int) Order::whereIn('status', self::PAID)
            ->whereBetween('paid_at', [$from, $to])
            ->sum('total');
    }

    /** Totaux des ventes payées, jour par jour, sur 30 jours. */
    private function salesChart(): array
    {
        $start = today()->subDays(29);
        $orders = Order::whereIn('status', self::PAID)
            ->where('paid_at', '>=', $start)
            ->get(['total', 'paid_at']);

        $byDay = [];
        for ($i = 0; $i < 30; $i++) {
            $byDay[$start->copy()->addDays($i)->toDateString()] = 0;
        }
        foreach ($orders as $order) {
            $day = $order->paid_at?->toDateString();
            if ($day !== null && isset($byDay[$day])) {
                $byDay[$day] += $order->total;
            }
        }

        return collect($byDay)->map(fn ($total, $date) => ['date' => $date, 'total' => $total])->values()->all();
    }

    /** Top 5 des produits par quantité vendue (commandes payées). */
    private function topProducts(): array
    {
        return OrderItem::query()
            ->selectRaw('product_id, product_name, SUM(quantity) as qty')
            ->whereHas('order', fn ($q) => $q->whereIn('status', self::PAID))
            ->groupBy('product_id', 'product_name')
            ->orderByDesc('qty')
            ->limit(5)
            ->get()
            ->map(fn ($row) => ['product_id' => $row->product_id, 'name' => $row->product_name, 'quantity' => (int) $row->qty])
            ->all();
    }

    private function recentOrders(): array
    {
        return Order::with('user:id,first_name,last_name')
            ->latest()
            ->limit(8)
            ->get()
            ->map(fn (Order $o) => [
                'id' => $o->id,
                'reference' => $o->reference,
                'client' => $o->user?->fullName(),
                'total' => $o->total,
                'status' => $o->status->value,
                'status_label' => $o->status->label(),
                'created_at' => $o->created_at?->toIso8601String(),
            ])->all();
    }
}
