<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/** Migration qui renomme les produits fictifs en vrais modèles de marques, en gardant leur id. */
class CatalogueVraiesMarquesTest extends TestCase
{
    use RefreshDatabase;

    private function produitFictif(string $slug, string $marque = 'Novatek'): Product
    {
        $category = Category::query()->firstOrCreate(['slug' => 'demo'], ['name' => 'Demo']);
        $brand = Brand::query()->firstOrCreate(['name' => $marque], ['slug' => strtolower($marque)]);

        return Product::query()->create([
            'category_id' => $category->id, 'brand_id' => $brand->id,
            'name' => 'Ancien '.$slug, 'slug' => $slug, 'sku' => strtoupper(substr(md5($slug), 0, 8)),
            'price' => 10000, 'stock' => 5, 'is_active' => true,
        ]);
    }

    private function lancerMigration(): void
    {
        $migration = require database_path('migrations/2026_12_17_000002_catalogue_vraies_marques.php');
        $migration->up();
    }

    public function test_le_produit_fictif_devient_un_vrai_modele_avec_photo_detouree(): void
    {
        $produit = $this->produitFictif('novatek-air-14');
        ProductImage::query()->create([
            'product_id' => $produit->id, 'url_small' => 'https://thumb.wikimedia.org/x.jpg',
            'url_medium' => 'https://thumb.wikimedia.org/x.jpg', 'url_large' => 'https://thumb.wikimedia.org/x.jpg', 'alt' => 'x', 'position' => 0,
        ]);

        $this->lancerMigration();

        $produit->refresh();
        $this->assertSame('hp-elitebook-840-g8', $produit->slug);
        $this->assertSame('HP', $produit->brand->name);
        $this->assertSame(['/produits/hp-elitebook-840-g8-500.webp'], $produit->images()->pluck('url_small')->all());
        $this->assertDatabaseMissing('brands', ['name' => 'Novatek']);
    }

    public function test_une_photo_ajoutee_par_l_admin_est_conservee(): void
    {
        $produit = $this->produitFictif('novatek-air-14');
        ProductImage::query()->create([
            'product_id' => $produit->id, 'url_small' => 'https://cdn.example.com/a.webp',
            'url_medium' => 'https://cdn.example.com/a.webp', 'url_large' => 'https://cdn.example.com/a.webp', 'alt' => 'x', 'position' => 0,
        ]);

        $this->lancerMigration();

        $this->assertSame(['https://cdn.example.com/a.webp'], $produit->images()->pluck('url_small')->all());
    }

    public function test_toutes_les_photos_du_catalogue_existent(): void
    {
        $catalogue = require database_path('data/catalogue-vitrine.php');
        $this->assertCount(24, $catalogue);
        // Les photos sont dans le dossier du front (présent en CI, absent du conteneur PHP local)
        if (! is_dir(base_path('../frontend/public/produits'))) {
            $this->markTestSkipped('Dossier frontend/public/produits absent.');
        }
        foreach ($catalogue as $p) {
            foreach (['small', 'large'] as $taille) {
                $this->assertFileExists(base_path('../frontend/public'.$p['image'][$taille]));
            }
        }
    }
}
