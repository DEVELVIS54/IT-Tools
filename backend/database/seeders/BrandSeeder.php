<?php

namespace Database\Seeders;

use App\Models\Brand;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/** Marques du catalogue de démonstration (voir database/data/catalogue-vitrine.php). */
class BrandSeeder extends Seeder
{
    public function run(): void
    {
        $catalogue = require database_path('data/catalogue-vitrine.php');
        foreach (array_unique(array_column($catalogue, 'marque')) as $name) {
            Brand::query()->firstOrCreate(['name' => $name], ['slug' => Str::slug($name)]);
        }
    }
}
