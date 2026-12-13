<?php

namespace App\Http\Requests\Shop;

use App\Enums\NavigationEventType;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class TrackEventRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'type' => ['required', Rule::in(array_column(NavigationEventType::cases(), 'value'))],
            'product_id' => ['nullable', 'integer'],
            'category_id' => ['nullable', 'integer'],
            'query' => ['nullable', 'string', 'max:120'],
        ];
    }
}
