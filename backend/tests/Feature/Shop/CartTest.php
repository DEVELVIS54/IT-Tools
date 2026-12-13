<?php

namespace Tests\Feature\Shop;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;

class CartTest extends ShopTestCase
{
    use RefreshDatabase;

    public function test_un_invite_peut_ajouter_au_panier_et_recoit_un_cookie(): void
    {
        $product = $this->makeProduct();

        $response = $this->postJson('/api/v1/cart/items', ['product_id' => $product->id, 'quantity' => 2]);

        $response->assertOk()
            ->assertJsonPath('data.count', 2)
            ->assertJsonPath('data.subtotal', 200000)
            ->assertJsonPath('data.items.0.product_id', $product->id);
        $response->assertCookie('cart_token');
    }

    public function test_un_client_connecte_a_son_propre_panier(): void
    {
        $user = User::factory()->create();
        $product = $this->makeProduct();

        $this->actingAs($user, 'web')->postJson('/api/v1/cart/items', ['product_id' => $product->id, 'quantity' => 1])
            ->assertOk()
            ->assertJsonPath('data.count', 1);

        $this->assertDatabaseHas('carts', ['user_id' => $user->id]);
    }

    public function test_la_quantite_ne_depasse_pas_le_stock(): void
    {
        $user = User::factory()->create();
        $product = $this->makeProduct(['stock' => 3]);

        $this->actingAs($user, 'web')->postJson('/api/v1/cart/items', ['product_id' => $product->id, 'quantity' => 10])
            ->assertOk()
            ->assertJsonPath('data.items.0.quantity', 3);
    }

    public function test_mise_a_jour_et_suppression_d_une_ligne(): void
    {
        $user = User::factory()->create();
        $product = $this->makeProduct();
        $this->actingAs($user, 'web');

        $this->postJson('/api/v1/cart/items', ['product_id' => $product->id, 'quantity' => 2])->assertOk();
        $this->putJson("/api/v1/cart/items/{$product->id}", ['quantity' => 5])
            ->assertOk()->assertJsonPath('data.count', 5);
        $this->deleteJson("/api/v1/cart/items/{$product->id}")
            ->assertOk()->assertJsonPath('data.count', 0);
    }

    public function test_refus_d_un_produit_inexistant(): void
    {
        $this->postJson('/api/v1/cart/items', ['product_id' => 99999, 'quantity' => 1])
            ->assertStatus(422)->assertJsonValidationErrors(['product_id']);
    }
}
