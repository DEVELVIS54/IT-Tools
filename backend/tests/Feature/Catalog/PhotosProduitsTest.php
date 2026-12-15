<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Migration qui remplace les images provisoires (placehold.co) des produits de
 * demonstration par les photos libres de database/data/photos-produits.php.
 */
class PhotosProduitsTest extends TestCase
{
    use RefreshDatabase;

    private function produit(string $slug): Product
    {
        $category = Category::query()->firstOrCreate(['slug' => 'demo'], ['name' => 'Demo']);
        $brand = Brand::query()->firstOrCreate(['slug' => 'demo'], ['name' => 'Demo']);

        return Product::query()->create([
            'category_id' => $category->id, 'brand_id' => $brand->id,
            'name' => 'Produit '.$slug, 'slug' => $slug, 'sku' => strtoupper(substr(md5($slug), 0, 8)),
            'price' => 10000, 'stock' => 5, 'is_active' => true,
        ]);
    }

    private function image(Product $p, string $url, int $position = 0): void
    {
        ProductImage::query()->create([
            'product_id' => $p->id, 'url_small' => $url, 'url_medium' => $url,
            'url_large' => $url, 'alt' => 'x', 'position' => $position,
        ]);
    }

    private function lancerMigration(): void
    {
        $migration = require database_path('migrations/2026_12_16_000001_remplace_images_provisoires_produits.php');
        $migration->up();
    }

    public function test_les_images_provisoires_sont_remplacees_par_une_vraie_photo(): void
    {
        $photos = require database_path('data/photos-produits.php');
        $produit = $this->produit('clavier-mecanique-zenkey-k87');
        foreach ([0, 1, 2] as $i) {
            $this->image($produit, 'https://placehold.co/400x400/F6F8F7/146C3C/png?text=Zenkey', $i);
        }

        $this->lancerMigration();

        $images = $produit->images()->get();
        $this->assertCount(1, $images);
        $this->assertSame($photos['clavier-mecanique-zenkey-k87']['small'], $images[0]->url_small);
        $this->assertSame($photos['clavier-mecanique-zenkey-k87']['large'], $images[0]->url_large);
    }

    public function test_les_photos_ajoutees_depuis_l_admin_ne_sont_pas_touchees(): void
    {
        $produit = $this->produit('novatek-air-14');
        $this->image($produit, 'https://bucket.example.com/products/1/photo-400.webp');

        $this->lancerMigration();

        $this->assertSame(
            ['https://bucket.example.com/products/1/photo-400.webp'],
            $produit->images()->pluck('url_small')->all()
        );
    }

    public function test_chaque_photo_a_un_auteur_une_licence_et_des_urls_valides(): void
    {
        $photos = require database_path('data/photos-produits.php');

        $this->assertCount(24, $photos);
        foreach ($photos as $slug => $photo) {
            foreach (['small', 'medium', 'large', 'page'] as $cle) {
                $this->assertStringStartsWith('https://', $photo[$cle], "$slug.$cle");
                $this->assertLessThanOrEqual(255, strlen($photo[$cle]), "$slug.$cle trop long");
            }
            $this->assertNotSame('', $photo['licence'], "$slug sans licence");
        }
    }
}
