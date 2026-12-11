<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CatalogPublicTest extends TestCase
{
    use RefreshDatabase;

    private Category $category;

    private Brand $brand;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Accept' => 'application/json']);

        $this->category = Category::query()->create(['name' => 'Ordinateurs portables', 'slug' => 'portables', 'position' => 1]);
        $this->brand = Brand::query()->create(['name' => 'Novatek', 'slug' => 'novatek']);
    }

    private function product(array $attrs = []): Product
    {
        static $n = 0;
        $n++;

        return Product::query()->create(array_merge([
            'category_id' => $this->category->id,
            'brand_id' => $this->brand->id,
            'name' => "Produit {$n}",
            'slug' => "produit-{$n}",
            'sku' => "ITT-TEST-{$n}",
            'price' => 100000,
            'stock' => 10,
            'is_active' => true,
        ], $attrs));
    }

    public function test_liste_des_categories_actives(): void
    {
        Category::query()->create(['name' => 'Inactive', 'slug' => 'inactive', 'is_active' => false]);

        $this->getJson('/api/v1/categories')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', 'portables');
    }

    public function test_liste_des_produits_paginee(): void
    {
        for ($i = 0; $i < 25; $i++) {
            $this->product();
        }

        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonCount(20, 'data.items')
            ->assertJsonPath('data.pagination.total', 25)
            ->assertJsonPath('data.pagination.last_page', 2);
    }

    public function test_les_produits_inactifs_sont_masques(): void
    {
        $this->product(['is_active' => true]);
        $this->product(['is_active' => false]);

        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1);
    }

    public function test_filtre_par_prix_et_tri(): void
    {
        $this->product(['name' => 'Cher', 'slug' => 'cher', 'sku' => 'C1', 'price' => 500000]);
        $this->product(['name' => 'Pas cher', 'slug' => 'pas-cher', 'sku' => 'C2', 'price' => 50000]);

        $this->getJson('/api/v1/products?price_min=100000')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1)
            ->assertJsonPath('data.items.0.name', 'Cher');

        $this->getJson('/api/v1/products?sort=prix_asc')
            ->assertOk()
            ->assertJsonPath('data.items.0.price', 50000);
    }

    public function test_recherche_par_nom(): void
    {
        $this->product(['name' => 'Clavier mécanique', 'slug' => 'clavier', 'sku' => 'K1']);
        $this->product(['name' => 'Souris', 'slug' => 'souris', 'sku' => 'S1']);

        $this->getJson('/api/v1/products?q=clavier')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1)
            ->assertJsonPath('data.items.0.name', 'Clavier mécanique');
    }

    public function test_fiche_produit_par_slug(): void
    {
        $this->product(['name' => 'Novatek Air 14', 'slug' => 'novatek-air-14', 'sku' => 'A14', 'compare_at_price' => 120000]);

        $this->getJson('/api/v1/products/novatek-air-14')
            ->assertOk()
            ->assertJsonPath('data.slug', 'novatek-air-14')
            ->assertJsonPath('data.discount_percent', 17)
            ->assertJsonStructure(['data' => ['specs', 'category' => ['slug'], 'brand' => ['name'], 'images']]);
    }

    public function test_fiche_produit_inactif_renvoie_404(): void
    {
        $this->product(['slug' => 'cache', 'sku' => 'H1', 'is_active' => false]);

        $this->getJson('/api/v1/products/cache')->assertNotFound();
    }
}
