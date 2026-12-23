<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\OrderStatus;
use App\Enums\UserRole;
use App\Http\Controllers\Controller;
use App\Models\User;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use App\Support\Like;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminCustomerController extends Controller
{
    private const PAID = [OrderStatus::Payee->value, OrderStatus::Expediee->value, OrderStatus::Livree->value];

    public function index(Request $request): JsonResponse
    {
        $query = User::query()->where('role', UserRole::Client->value);

        if ($search = trim((string) $request->query('q', ''))) {
            $query->where(fn (Builder $q) => $q->whereLike('first_name', Like::contains($search))
                ->orWhereLike('last_name', Like::contains($search))
                ->orWhereLike('email', Like::contains($search)));
        }
        if ($request->query('blocked') === '1') {
            $query->where('is_blocked', true);
        }

        $page = $query->withCount('orders')->latest()->paginate(15)->withQueryString();

        return ApiResponse::success([
            'items' => $page->through(fn (User $u) => [
                'id' => $u->id,
                'full_name' => $u->fullName(),
                'email' => $u->email,
                'phone' => $u->phone,
                'orders_count' => $u->orders_count,
                'is_blocked' => $u->is_blocked,
                'email_verified' => $u->email_verified_at !== null,
                'created_at' => $u->created_at?->toIso8601String(),
            ])->items(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(User $customer): JsonResponse
    {
        abort_if($customer->isAdmin(), 404, 'Client introuvable.');

        $orders = $customer->orders()->latest()->limit(20)->get();
        $totalSpent = (int) $customer->orders()->whereIn('status', self::PAID)->sum('total');

        return ApiResponse::success([
            'id' => $customer->id,
            'full_name' => $customer->fullName(),
            'email' => $customer->email,
            'phone' => $customer->phone,
            'is_blocked' => $customer->is_blocked,
            'total_spent' => $totalSpent,
            'orders' => $orders->map(fn ($o) => [
                'id' => $o->id,
                'reference' => $o->reference,
                'total' => $o->total,
                'status' => $o->status->value,
                'status_label' => $o->status->label(),
                'created_at' => $o->created_at?->toIso8601String(),
            ]),
        ]);
    }

    public function toggleBlock(Request $request, User $customer): JsonResponse
    {
        abort_if($customer->isAdmin(), 422, 'Impossible de bloquer un administrateur.');

        // Affectation directe : is_blocked n'est pas dans $fillable (securite)
        $customer->is_blocked = ! $customer->is_blocked;
        $customer->save();

        AdminLogger::log($request->user(), $customer->is_blocked ? 'customer.blocked' : 'customer.unblocked', $customer);

        return ApiResponse::success(
            ['id' => $customer->id, 'is_blocked' => $customer->is_blocked],
            $customer->is_blocked ? 'Compte bloque.' : 'Compte debloque.'
        );
    }
}