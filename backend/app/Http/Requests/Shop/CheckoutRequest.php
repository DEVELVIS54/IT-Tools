<?php

namespace App\Http\Requests\Shop;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CheckoutRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            // Soit une adresse enregistrée, soit une adresse saisie à la volée
            'address_id' => ['nullable', 'integer', Rule::exists('addresses', 'id')->where('user_id', $this->user()->id)],
            'address' => ['nullable', 'array', 'required_without:address_id'],
            'address.full_name' => ['required_with:address', 'string', 'max:160'],
            'address.phone' => ['required_with:address', 'string', 'max:30', 'regex:/^[0-9+\s().-]{6,30}$/'],
            'address.city' => ['required_with:address', 'string', 'max:100'],
            'address.district' => ['nullable', 'string', 'max:120'],
            'address.street' => ['nullable', 'string', 'max:200'],
            'address.details' => ['nullable', 'string', 'max:300'],
            'save_address' => ['sometimes', 'boolean'],
            'promo_code' => ['nullable', 'string', 'max:40'],
        ];
    }
}
