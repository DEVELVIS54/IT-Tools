<?php

namespace Database\Seeders;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/** Produits de démonstration aux vraies marques : 3 par catégorie (prix en FCFA). */
class ProductSeeder extends Seeder
{
    public function run(): void
    {
        $categories = Category::query()->pluck('id', 'slug');
        $catalogue = require database_path('data/catalogue-vitrine.php');

        // Catégorie de chaque produit (même ordre que l'ancien catalogue : 3 par catégorie)
        $parCategorie = [
            'ordinateurs-portables', 'ordinateurs-de-bureau', 'composants', 'peripheriques',
            'stockage', 'reseau', 'accessoires', 'telephones-et-tablettes',
        ];
        $stocks = [12, 5, 20, 6, 15, 4, 10, 25, 3, 30, 8, 18, 60, 22, 14, 9, 16, 80, 35, 28, 90, 11, 7, 2];

        foreach (array_values($catalogue) as $i => $p) {
            $brand = Brand::query()->firstOrCreate(['name' => $p['marque']], ['slug' => Str::slug($p['marque'])]);

            $product = Product::query()->create([
                'category_id' => $categories[$parCategorie[intdiv($i, 3)]],
                'brand_id' => $brand->id,
                'name' => $p['nom'],
                'slug' => $p['slug'],
                'sku' => 'ITT-'.str_pad((string) ($i + 1), 5, '0', STR_PAD_LEFT),
                'short_description' => $p['resume'],
                'description' => $p['resume'].' Produit présenté sur IT Tools, site de démonstration (projet portfolio).',
                'price' => $p['prix'],
                'compare_at_price' => $p['prix_barre'],
                'stock' => $stocks[$i],
                'low_stock_threshold' => 5,
                'specs' => $p['caracteristiques'],
                'is_featured' => $p['vedette'],
                'is_active' => true,
            ]);

            ProductImage::query()->create([
                'product_id' => $product->id,
                'url_small' => $p['image']['small'],
                'url_medium' => $p['image']['medium'],
                'url_large' => $p['image']['large'],
                'alt' => $p['nom'],
                'position' => 0,
            ]);
        }
    }
}
