<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminPaymentController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Payment::query()->with('order:id,reference,user_id', 'order.user:id,first_name,last_name');

        if ($status = $request->query('status')) {
            $query->where('status', $status);
        }

        $page = $query->latest()->paginate(15)->withQueryString();

        return ApiResponse::success([
            'items' => $page->through(fn (Payment $p) => [
                'id' => $p->id,
                'reference' => $p->order?->reference,
                'client' => $p->order?->user?->fullName(),
                'method' => $p->method?->value,
                'amount' => $p->amount,
                'status' => $p->status->value,
                'transaction_id' => $p->fedapay_transaction_id,
                'paid_at' => $p->paid_at?->toIso8601String(),
                'created_at' => $p->created_at?->toIso8601String(),
            ])->items(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }
}
