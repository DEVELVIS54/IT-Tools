<?php

namespace App\Http\Requests\Shop;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateProfileRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'first_name' => ['required', 'string', 'max:80'],
            'last_name' => ['required', 'string', 'max:80'],
            'phone' => ['nullable', 'string', 'max:30', 'regex:/^[0-9+\s().-]{6,30}$/'],
            'email' => ['required', 'email', 'max:255', Rule::unique('users', 'email')->ignore($this->user()->id)],
            // Changer d'e-mail permettrait de voler le compte via « mot de passe oublié »
            'current_password' => $this->emailChanges()
                ? ['required', 'string', 'current_password:web']
                : ['exclude'],
        ];
    }

    public function messages(): array
    {
        return [
            'current_password.required' => 'Saisissez votre mot de passe actuel pour changer d\'adresse e-mail.',
            'current_password.current_password' => 'Le mot de passe actuel est incorrect.',
        ];
    }

    public function emailChanges(): bool
    {
        return $this->input('email') !== $this->user()->email;
    }
}
