<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\OrderStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\UpdateOrderStatusRequest;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Services\Order\OrderStatusService;
use App\Support\ApiResponse;
use App\Support\Like;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use RuntimeException;

class AdminOrderController extends Controller
{
    public function __construct(private readonly OrderStatusService $statusService) {}

    public function index(Request $request): JsonResponse
    {
        $query = Order::query()->with('user:id,first_name,last_name');

        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }
        if ($search = trim((string) $request->query('q', ''))) {
            $query->where(function (Builder $q) use ($search) {
                $q->whereLike('reference', Like::contains($search))
                    ->orWhereHas('user', fn (Builder $u) => $u->whereLike('first_name', Like::contains($search))
                        ->orWhereLike('last_name', Like::contains($search))
                        ->orWhereLike('email', Like::contains($search)));
            });
        }
        if ($from = $request->query('from')) {
            $query->whereDate('created_at', '>=', $from);
        }
        if ($to = $request->query('to')) {
            $query->whereDate('created_at', '<=', $to);
        }

        $page = $query->latest()->paginate(15)->withQueryString();

        return ApiResponse::success([
            'items' => $page->through(fn (Order $o) => [
                'id' => $o->id,
                'reference' => $o->reference,
                'client' => $o->user?->fullName(),
                'total' => $o->total,
                'status' => $o->status->value,
                'status_label' => $o->status->label(),
                'created_at' => $o->created_at?->toIso8601String(),
            ])->items(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Order $order): JsonResponse
    {
        return ApiResponse::success(new OrderResource($order->load(['items', 'payment', 'user'])));
    }

    public function updateStatus(UpdateOrderStatusRequest $request, Order $order): JsonResponse
    {
        try {
            $order = $this->statusService->change(
                $order->load('items'),
                OrderStatus::from($request->validated()['status']),
                $request->user(),
                $request->input('reason'),
            );
        } catch (RuntimeException $e) {
            return ApiResponse::error($e->getMessage(), null, 422);
        }

        return ApiResponse::success(new OrderResource($order->load(['items', 'payment'])), 'Statut mis à jour.');
    }
}
