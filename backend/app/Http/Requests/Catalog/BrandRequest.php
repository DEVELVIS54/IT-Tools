<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class BrandRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $brandId = $this->route('brand')?->id;

        return [
            'name' => ['required', 'string', 'max:120'],
            'logo_url' => ['nullable', 'url', 'max:255'],
            'slug' => [
                'sometimes', 'string', 'max:140', 'alpha_dash',
                Rule::unique('brands', 'slug')->ignore($brandId),
            ],
        ];
    }
}
