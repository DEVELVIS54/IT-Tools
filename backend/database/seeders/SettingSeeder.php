<?php

namespace Database\Seeders;

use App\Models\Setting;
use Illuminate\Database\Seeder;

class SettingSeeder extends Seeder
{
    public function run(): void
    {
        $settings = [
            'boutique' => [
                'shop.name' => 'IT Tools',
                'shop.slogan' => 'Le matériel informatique qui vous suit',
                'shop.address' => '[Adresse à compléter], Ouagadougou',
                'shop.currency' => 'XOF',
                'shop.maintenance' => false,
                'shop.announcement' => 'Livraison rapide · Paiement sécurisé · Support 7j/7',
            ],
            'contact' => [
                'contact.phone' => '+226 00 00 00 00',
                'contact.whatsapp' => '+22600000000',
                'contact.email' => 'support@ittools.test',
            ],
            'livraison' => [
                'shipping.fee' => 1500,
                'shipping.free_threshold' => 100000,
                'shipping.zones' => ['Ouagadougou', 'Bobo-Dioulasso', 'Koudougou'],
            ],
            'commandes' => [
                'orders.auto_cancel_minutes' => 30,
                'stock.low_threshold' => 5,
            ],
            'paiement' => [
                'payment.methods' => ['orange_money', 'moov_money', 'card'],
                'payment.mode' => 'sandbox',
            ],
            'emails' => [
                'emails.enabled' => [
                    'welcome' => true,
                    'order_confirmed' => true,
                    'payment_confirmed' => true,
                    'order_shipped' => true,
                    'order_delivered' => true,
                    'order_cancelled' => true,
                    'chat_message' => true,
                    'admin_low_stock' => true,
                    'admin_new_order' => true,
                ],
            ],
        ];

        foreach ($settings as $group => $values) {
            foreach ($values as $key => $value) {
                Setting::put($group, $key, $value);
            }
        }
    }
}
