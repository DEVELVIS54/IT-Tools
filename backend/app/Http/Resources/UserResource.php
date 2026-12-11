<?php

namespace App\Http\Resources;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin User
 */
class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'first_name' => $this->first_name,
            'last_name' => $this->last_name,
            'full_name' => $this->fullName(),
            'email' => $this->email,
            'phone' => $this->phone,
            'role' => $this->role->value,
            'is_admin' => $this->isAdmin(),
            'email_verified' => $this->email_verified_at !== null,
            'personalization_consent' => $this->personalization_consent,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
