<?php

namespace Tests\Feature\Shop;

use App\Models\User;
use App\Models\Cart;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;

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

    public function test_une_simple_visite_ne_cree_pas_de_panier(): void
    {
        $this->getJson('/api/v1/cart')->assertOk()->assertJsonPath('data.count', 0)->assertCookieMissing('cart_token');
        $this->deleteJson('/api/v1/cart')->assertOk();
        $this->deleteJson('/api/v1/cart/items/1')->assertOk();
        // Cookie bricolé : ignoré, sans erreur PostgreSQL
        $this->withCredentials()->withUnencryptedCookie('cart_token', 'pas-un-uuid')->getJson('/api/v1/cart')->assertOk();

        $this->assertDatabaseCount('carts', 0);
    }

    public function test_un_invite_retrouve_son_panier_avec_son_cookie(): void
    {
        config(['sanctum.stateful' => []]); // sans chiffrement des cookies
        $product = $this->makeProduct();
        $token = $this->postJson('/api/v1/cart/items', ['product_id' => $product->id, 'quantity' => 2])
            ->assertOk()->getCookie('cart_token', false)->getValue();

        $this->withCredentials()->withUnencryptedCookie('cart_token', $token);
        $this->getJson('/api/v1/cart')->assertOk()->assertJsonPath('data.count', 2);
        $this->putJson("/api/v1/cart/items/{$product->id}", ['quantity' => 3])->assertOk()->assertJsonPath('data.count', 3);
        $this->assertDatabaseCount('carts', 1);
    }

    public function test_cookie_du_panier_secure_quand_la_session_l_est(): void
    {
        $product = $this->makeProduct();
        // Le gestionnaire de cookies lit la config a sa creation
        config(['session.secure' => true]);
        $this->app->forgetInstance('cookie');

        $cookie = $this->postJson('/api/v1/cart/items', ['product_id' => $product->id, 'quantity' => 1])
            ->assertOk()->getCookie('cart_token', false);
        $this->assertTrue($cookie->isSecure());
    }

    public function test_purge_des_paniers_invites_abandonnes(): void
    {
        $product = $this->makeProduct();
        $creer = function (array $attrs, int $jours, bool $rempli) use ($product): Cart {
            $cart = Cart::create($attrs);
            if ($rempli) {
                $cart->items()->create(['product_id' => $product->id, 'quantity' => 1]);
            }
            Cart::whereKey($cart->id)->toBase()->update(['updated_at' => now()->subDays($jours)]);

            return $cart;
        };
        $invite = fn () => ['guest_token' => (string) Str::uuid()];

        $expire = $creer($invite(), 31, true);
        $vide = $creer($invite(), 2, false);
        $recent = $creer($invite(), 2, true);
        $client = $creer(['user_id' => User::factory()->create()->id], 90, true);

        $this->artisan('carts:purge-guests')->assertSuccessful();

        $this->assertModelMissing($expire);
        $this->assertModelMissing($vide);
        $this->assertModelExists($recent);
        $this->assertModelExists($client);
    }
}
