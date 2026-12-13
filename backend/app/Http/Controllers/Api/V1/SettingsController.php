<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Setting;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;

/** Paramètres publics de la boutique (en-tête, pied de page, contact). */
class SettingsController extends Controller
{
    public function public(): JsonResponse
    {
        return ApiResponse::success([
            'shop_name' => Setting::get('shop.name', 'IT Tools'),
            'slogan' => Setting::get('shop.slogan'),
            'announcement' => Setting::get('shop.announcement'),
            'contact_phone' => Setting::get('contact.phone'),
            'contact_whatsapp' => Setting::get('contact.whatsapp'),
            'contact_email' => Setting::get('contact.email'),
            'shipping_fee' => (int) Setting::get('shipping.fee', 0),
            'free_shipping_threshold' => (int) Setting::get('shipping.free_threshold', 0),
        ]);
    }
}
