<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shop\UpdatePasswordRequest;
use App\Http\Requests\Shop\UpdateProfileRequest;
use App\Http\Resources\UserResource;
use App\Notifications\EmailChangedNotification;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Notification;

class ProfileController extends Controller
{
    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->safe()->except('current_password');
        $oldEmail = $user->email;
        $emailChanged = $data['email'] !== $oldEmail;

        $user->fill($data);
        if ($emailChanged) {
            // Affectation directe : email_verified_at n'est pas dans $fillable,
            // update() l'ignorait et la nouvelle adresse restait « vérifiée ».
            $user->email_verified_at = null;
        }
        $user->save();

        if ($emailChanged) {
            // L'adresse est déjà changée : un e-mail en échec ne doit pas renvoyer d'erreur
            rescue(fn () => $user->sendEmailVerificationNotification());
            rescue(fn () => Notification::route('mail', $oldEmail)
                ->notify(new EmailChangedNotification($user->first_name, $user->email)));
        }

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
