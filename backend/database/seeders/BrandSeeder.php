<?php

namespace Database\Seeders;

use App\Models\Brand;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/** Marques fictives (cahier des charges, section 17). */
class BrandSeeder extends Seeder
{
    public function run(): void
    {
        foreach (['Novatek', 'Kyron', 'Voltis', 'Pixelis', 'Lumio', 'Orbix', 'Sahel Tech', 'Zenkey'] as $name) {
            Brand::query()->create(['name' => $name, 'slug' => Str::slug($name)]);
        }
    }
}
