<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Models\Setting;
use App\Support\AdminLogger;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Coordonnees de la boutique modifiables par l'admin (telephone, WhatsApp, e-mail, livraison). */
class AdminSettingsController extends Controller
{
    /** cle du formulaire => [groupe, cle du parametre] */
    private const CHAMPS = [
        'contact_phone' => ['contact', 'contact.phone'],
        'contact_whatsapp' => ['contact', 'contact.whatsapp'],
        'contact_email' => ['contact', 'contact.email'],
        'shop_address' => ['boutique', 'shop.address'],
        'announcement' => ['boutique', 'shop.announcement'],
        'shipping_fee' => ['livraison', 'shipping.fee'],
        'free_shipping_threshold' => ['livraison', 'shipping.free_threshold'],
    ];

    public function show(): JsonResponse
    {
        return ApiResponse::success($this->valeurs());
    }

    public function update(Request $request): JsonResponse
    {
        $tel = ['nullable', 'string', 'max:30', 'regex:/^[0-9+\s().-]{6,30}$/'];
        $data = $request->validate([
            'contact_phone' => $tel,
            'contact_whatsapp' => $tel,
            'contact_email' => ['nullable', 'email', 'max:255'],
            'shop_address' => ['nullable', 'string', 'max:255'],
            'announcement' => ['nullable', 'string', 'max:200'],
            'shipping_fee' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'free_shipping_threshold' => ['nullable', 'integer', 'min:0', 'max:100000000'],
        ]);

        foreach ($data as $champ => $valeur) {
            [$groupe, $cle] = self::CHAMPS[$champ];
            Setting::put($groupe, $cle, is_string($valeur) ? trim($valeur) : $valeur);
        }
        AdminLogger::log($request->user(), 'settings.updated', null, $data, $request);

        return ApiResponse::success($this->valeurs(), 'Paramètres enregistrés.');
    }

    private function valeurs(): array
    {
        $out = [];
        foreach (self::CHAMPS as $champ => [, $cle]) {
            $out[$champ] = Setting::get($cle);
        }

        return $out;
    }
}
