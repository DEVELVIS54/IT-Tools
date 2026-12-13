<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\UpdatePasswordRequest;
use App\Http\Requests\Shop\UpdateProfileRequest;
use App\Http\Resources\UserResource;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;

class ProfileController extends Controller
{
    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->validated();

        // Si l'e-mail change, il doit être revérifié
        if ($data['email'] !== $user->email) {
            $data['email_verified_at'] = null;
        }
        $user->update($data);

        return ApiResponse::success(new UserResource($user->refresh()), 'Profil mis à jour.');
    }

    public function updatePassword(UpdatePasswordRequest $request): JsonResponse
    {
        $user = $request->user();
        $user->update(['password' => $request->validated()['password']]);

        // Déconnecte les autres sessions de ce compte
        DB::table('sessions')->where('user_id', $user->id)
            ->where('id', '!=', $request->session()->getId())
            ->delete();

        return ApiResponse::success(null, 'Mot de passe modifié.');
    }
}
