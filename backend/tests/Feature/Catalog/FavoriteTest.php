<?php

namespace Tests\Feature\Catalog;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class FavoriteTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    private Product $product;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200']]);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);

        $this->user = User::factory()->create();
        $category = Category::query()->create(['name' => 'Périphériques', 'slug' => 'peripheriques']);
        $brand = Brand::query()->create(['name' => 'Zenkey', 'slug' => 'zenkey']);
        $this->product = Product::query()->create([
            'category_id' => $category->id,
            'brand_id' => $brand->id,
            'name' => 'Clavier Zenkey',
            'slug' => 'clavier-zenkey',
            'sku' => 'ITT-KB-01',
            'price' => 39000,
            'stock' => 10,
            'is_active' => true,
        ]);
    }

    public function test_un_visiteur_ne_peut_pas_voir_ses_favoris(): void
    {
        $this->getJson('/api/v1/favorites')->assertUnauthorized();
    }

    public function test_ajout_et_retrait_d_un_favori(): void
    {
        $this->actingAs($this->user, 'web');

        $this->postJson("/api/v1/favorites/{$this->product->id}")
            ->assertCreated()
            ->assertJsonPath('data.product_id', $this->product->id);
        $this->assertDatabaseHas('favorites', ['user_id' => $this->user->id, 'product_id' => $this->product->id]);

        $this->getJson('/api/v1/favorites')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', 'clavier-zenkey');

        $this->deleteJson("/api/v1/favorites/{$this->product->id}")->assertOk();
        $this->assertDatabaseMissing('favorites', ['user_id' => $this->user->id, 'product_id' => $this->product->id]);
    }

    public function test_ajouter_deux_fois_ne_cree_pas_de_doublon(): void
    {
        $this->actingAs($this->user, 'web');
        $this->postJson("/api/v1/favorites/{$this->product->id}")->assertCreated();
        $this->postJson("/api/v1/favorites/{$this->product->id}")->assertCreated();

        $this->assertSame(1, $this->user->favorites()->count());
    }

    public function test_liste_des_identifiants_favoris(): void
    {
        $this->user->favorites()->attach($this->product->id);

        $this->actingAs($this->user, 'web')->getJson('/api/v1/favorites/ids')
            ->assertOk()
            ->assertJsonPath('data.0', $this->product->id);
    }
}
