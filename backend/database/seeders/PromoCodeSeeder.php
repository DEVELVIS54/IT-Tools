<?php

namespace Database\Seeders;

use App\Models\PromoCode;
use Illuminate\Database\Seeder;

class PromoCodeSeeder extends Seeder
{
    public function run(): void
    {
        PromoCode::query()->create([
            'code' => 'BIENVENUE10',
            'type' => 'percent',
            'value' => 10,
            'min_order_amount' => 20000,
            'max_uses' => 500,
            'is_active' => true,
        ]);

        PromoCode::query()->create([
            'code' => 'NOEL5000',
            'type' => 'fixed',
            'value' => 5000,
            'min_order_amount' => 50000,
            'starts_at' => '2026-12-15 00:00:00',
            'ends_at' => '2026-12-31 23:59:59',
            'is_active' => true,
        ]);
    }
}
