<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AdminCatalogTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    private Category $category;

    private Brand $brand;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200'], 'app.url' => 'http://localhost:8000']);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);

        $this->admin = User::factory()->admin()->create();
        $this->category = Category::query()->create(['name' => 'Composants', 'slug' => 'composants']);
        $this->brand = Brand::query()->create(['name' => 'Kyron', 'slug' => 'kyron']);
    }

    private function payload(array $extra = []): array
    {
        return array_merge([
            'category_id' => $this->category->id,
            'brand_id' => $this->brand->id,
            'name' => 'Processeur Kyron R7',
            'sku' => 'ITT-CPU-01',
            'price' => 189000,
            'compare_at_price' => 205000,
            'stock' => 10,
            'specs' => ['Cœurs' => '8', 'Socket' => 'AM5'],
        ], $extra);
    }

    public function test_un_client_ne_peut_pas_creer_de_produit(): void
    {
        $client = User::factory()->create();

        $this->actingAs($client, 'web')->postJson('/api/v1/admin/products', $this->payload())
            ->assertForbidden();
    }

    public function test_admin_cree_un_produit_avec_slug_genere(): void
    {
        $this->actingAs($this->admin, 'web')->postJson('/api/v1/admin/products', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.slug', 'processeur-kyron-r7')
            ->assertJsonPath('data.discount_percent', 8);

        $this->assertDatabaseHas('products', ['sku' => 'ITT-CPU-01', 'slug' => 'processeur-kyron-r7']);
        $this->assertDatabaseHas('admin_logs', ['action' => 'product.created']);
    }

    public function test_slug_unique_en_cas_de_doublon_de_nom(): void
    {
        $this->actingAs($this->admin, 'web');
        $this->postJson('/api/v1/admin/products', $this->payload(['sku' => 'A']))->assertCreated();
        $this->postJson('/api/v1/admin/products', $this->payload(['sku' => 'B']))
            ->assertCreated()
            ->assertJsonPath('data.slug', 'processeur-kyron-r7-2');
    }

    public function test_prix_barre_doit_etre_superieur_au_prix(): void
    {
        $this->actingAs($this->admin, 'web')
            ->postJson('/api/v1/admin/products', $this->payload(['compare_at_price' => 100000]))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['compare_at_price']);
    }

    public function test_sku_unique(): void
    {
        $this->actingAs($this->admin, 'web');
        $this->postJson('/api/v1/admin/products', $this->payload())->assertCreated();
        $this->postJson('/api/v1/admin/products', $this->payload(['name' => 'Autre']))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['sku']);
    }

    public function test_mise_a_jour_du_stock(): void
    {
        $product = Product::query()->create($this->payload() + ['slug' => 'p1']);

        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/products/{$product->id}/stock", ['stock' => 3, 'low_stock_threshold' => 5])
            ->assertOk()
            ->assertJsonPath('data.stock', 3)
            ->assertJsonPath('data.low_stock', true);
    }

    public function test_suppression_douce_puis_restauration(): void
    {
        $product = Product::query()->create($this->payload() + ['slug' => 'p2']);
        $this->actingAs($this->admin, 'web');

        $this->deleteJson("/api/v1/admin/products/{$product->id}")->assertOk();
        $this->assertSoftDeleted('products', ['id' => $product->id]);

        $this->postJson("/api/v1/admin/products/{$product->id}/restore")->assertOk();
        $this->assertDatabaseHas('products', ['id' => $product->id, 'deleted_at' => null]);
    }

    public function test_liste_admin_inclut_les_produits_inactifs(): void
    {
        Product::query()->create($this->payload(['sku' => 'X', 'is_active' => false]) + ['slug' => 'inactif']);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/products?active=0')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 1);
    }

    public function test_creation_et_suppression_de_categorie(): void
    {
        $this->actingAs($this->admin, 'web');

        $response = $this->postJson('/api/v1/admin/categories', ['name' => 'Réseau'])
            ->assertCreated()
            ->assertJsonPath('data.slug', 'reseau');

        $id = $response->json('data.id');
        $this->deleteJson("/api/v1/admin/categories/{$id}")->assertOk();
        $this->assertDatabaseMissing('categories', ['id' => $id]);
    }

    public function test_categorie_non_vide_non_supprimable(): void
    {
        Product::query()->create($this->payload() + ['slug' => 'p3']);

        $this->actingAs($this->admin, 'web')->deleteJson("/api/v1/admin/categories/{$this->category->id}")
            ->assertStatus(422);
    }

    public function test_upload_photo_genere_trois_tailles_webp(): void
    {
        Storage::fake('public');
        $product = Product::query()->create($this->payload() + ['slug' => 'p4']);

        $file = UploadedFile::fake()->image('photo.jpg', 1200, 1200);

        $this->actingAs($this->admin, 'web')
            ->postJson("/api/v1/admin/products/{$product->id}/images", ['image' => $file])
            ->assertCreated()
            ->assertJsonPath('data.position', 0)
            ->assertJsonStructure(['data' => ['url_small', 'url_medium', 'url_large']]);

        $this->assertCount(3, Storage::disk('public')->allFiles('products/'.$product->id));
    }

    public function test_upload_refuse_une_image_trop_petite(): void
    {
        Storage::fake('public');
        $product = Product::query()->create($this->payload() + ['slug' => 'p5']);

        $this->actingAs($this->admin, 'web')
            ->postJson("/api/v1/admin/products/{$product->id}/images", [
                'image' => UploadedFile::fake()->image('petite.jpg', 400, 400),
            ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['image']);
    }
}
