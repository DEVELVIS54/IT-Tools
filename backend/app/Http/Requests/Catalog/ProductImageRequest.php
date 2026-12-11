<?php

namespace App\Http\Requests\Catalog;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** Règles d'upload : jpg/png/webp, 800 px minimum, 5 Mo maximum (cahier 18.3). */
class ProductImageRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'image' => [
                'required',
                'image',
                Rule::file()
                    ->types(['jpg', 'jpeg', 'png', 'webp'])
                    ->max(5 * 1024), // Ko
                'dimensions:min_width=800,min_height=800',
            ],
            'alt' => ['nullable', 'string', 'max:200'],
        ];
    }

    public function messages(): array
    {
        return [
            'image.dimensions' => 'La photo doit faire au moins 800 × 800 pixels.',
            'image.max' => 'La photo ne doit pas dépasser 5 Mo.',
        ];
    }
}
