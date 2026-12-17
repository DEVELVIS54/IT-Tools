<?php

use App\Models\Setting;
use Illuminate\Database\Migrations\Migration;

/**
 * Remplace les numeros provisoires (+226 00 00 00 00) par les vraies coordonnees :
 * les boutons Appeler / WhatsApp du site menaient nulle part.
 * Ne touche pas une valeur deja modifiee par l'admin.
 */
return new class extends Migration
{
    public function up(): void
    {
        $provisoires = [
            'contact.phone' => ['+226 00 00 00 00', '+226 54 79 14 68', 'contact'],
            'contact.whatsapp' => ['+22600000000', '+22654791468', 'contact'],
            'contact.email' => ['support@ittools.test', 'develvis76@gmail.com', 'contact'],
            'shop.address' => ['[Adresse à compléter], Ouagadougou', 'Ouagadougou, Burkina Faso', 'boutique'],
        ];

        foreach ($provisoires as $cle => [$ancien, $nouveau, $groupe]) {
            $actuel = Setting::query()->where('key', $cle)->value('value');
            if ($actuel === null || $actuel === $ancien) {
                Setting::put($groupe, $cle, $nouveau);
            }
        }
    }

    public function down(): void
    {
        // Rien : on ne remet pas de faux numeros.
    }
};
