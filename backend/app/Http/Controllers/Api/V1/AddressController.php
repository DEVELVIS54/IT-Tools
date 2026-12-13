<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\AddressRequest;
use App\Http\Resources\AddressResource;
use App\Models\Address;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AddressController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $addresses = $request->user()->addresses()->orderByDesc('is_default')->orderBy('id')->get();

        return ApiResponse::success(AddressResource::collection($addresses));
    }

    public function store(AddressRequest $request): JsonResponse
    {
        $data = $request->validated();
        $user = $request->user();

        // Première adresse : par défaut d'office
        if ($user->addresses()->doesntExist()) {
            $data['is_default'] = true;
        }

        $address = DB::transaction(function () use ($user, $data) {
            if ($data['is_default'] ?? false) {
                $user->addresses()->update(['is_default' => false]);
            }

            return $user->addresses()->create($data);
        });

        return ApiResponse::success(new AddressResource($address), 'Adresse ajoutée.', 201);
    }

    public function update(AddressRequest $request, Address $address): JsonResponse
    {
        $this->authorizeOwner($request, $address);
        $data = $request->validated();

        DB::transaction(function () use ($request, $address, $data) {
            if ($data['is_default'] ?? false) {
                $request->user()->addresses()->where('id', '!=', $address->id)->update(['is_default' => false]);
            }
            $address->update($data);
        });

        return ApiResponse::success(new AddressResource($address->refresh()), 'Adresse mise à jour.');
    }

    public function setDefault(Request $request, Address $address): JsonResponse
    {
        $this->authorizeOwner($request, $address);

        DB::transaction(function () use ($request, $address) {
            $request->user()->addresses()->update(['is_default' => false]);
            $address->update(['is_default' => true]);
        });

        return ApiResponse::success(new AddressResource($address->refresh()), 'Adresse par défaut définie.');
    }

    public function destroy(Request $request, Address $address): JsonResponse
    {
        $this->authorizeOwner($request, $address);
        $wasDefault = $address->is_default;
        $address->delete();

        // Reporte le "par défaut" sur une autre adresse s'il le faut
        if ($wasDefault) {
            $next = $request->user()->addresses()->orderBy('id')->first();
            $next?->update(['is_default' => true]);
        }

        return ApiResponse::success(null, 'Adresse supprimée.');
    }

    private function authorizeOwner(Request $request, Address $address): void
    {
        abort_unless($address->user_id === $request->user()->id, 403, 'Cette adresse ne vous appartient pas.');
    }
}
