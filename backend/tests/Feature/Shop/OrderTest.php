<?php

namespace Tests\Feature\Shop;

use App\Models\Address;
use App\Models\PromoCode;
use App\Models\User;
use App\Services\Order\OrderService;
use App\Enums\OrderStatus;
use Illuminate\Foundation\Testing\RefreshDatabase;

class OrderTest extends ShopTestCase
{
    use RefreshDatabase;

    private function userWithAddress(): array
    {
        $user = User::factory()->create();
        $address = Address::create([
            'user_id' => $user->id,
            'full_name' => 'Awa Ouedraogo',
            'phone' => '+226 70 00 00 00',
            'city' => 'Ouagadougou',
            'is_default' => true,
        ]);

        return [$user, $address];
    }

    private function remplirPanier(User $user, int $productId, int $qty = 1): void
    {
        $this->actingAs($user, 'web')->postJson('/api/v1/cart/items', ['product_id' => $productId, 'quantity' => $qty])->assertOk();
    }

    public function test_passage_de_commande_cree_la_commande_et_decremente_le_stock(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['stock' => 5, 'price' => 100000]);
        $this->remplirPanier($user, $product->id, 2);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address_id' => $address->id])
            ->assertCreated()
            ->assertJsonPath('data.status', 'en_attente')
            ->assertJsonPath('data.subtotal', 200000)
            ->assertJsonPath('data.items.0.quantity', 2);

        $this->assertSame(3, $product->fresh()->stock);
        $this->assertDatabaseCount('orders', 1);
        $this->assertSame(0, $user->cart->items()->count());
    }

    public function test_prix_copie_dans_la_commande(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['price' => 50000]);
        $this->remplirPanier($user, $product->id, 1);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address_id' => $address->id])->assertCreated();

        $product->update(['price' => 999999]);
        $this->assertDatabaseHas('order_items', ['product_id' => $product->id, 'unit_price' => 50000]);
    }

    public function test_idempotence_ne_cree_pas_deux_commandes(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['stock' => 10]);
        $this->remplirPanier($user, $product->id, 1);

        $headers = ['Idempotency-Key' => '8f14e45f-ceea-467f-a0e6-2e0c3c1a9b7d'];
        $first = $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address_id' => $address->id], $headers)->assertCreated();

        $this->remplirPanier($user, $product->id, 1);
        $second = $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address_id' => $address->id], $headers)->assertCreated();

        $this->assertSame($first->json('data.reference'), $second->json('data.reference'));
        $this->assertDatabaseCount('orders', 1);
    }

    public function test_cle_d_idempotence_non_uuid_refusee(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['stock' => 10]);
        $this->remplirPanier($user, $product->id, 1);

        $this->actingAs($user, 'web')
            ->postJson('/api/v1/orders', ['address_id' => $address->id], ['Idempotency-Key' => 'pas-un-uuid'])
            ->assertStatus(422);
        $this->assertDatabaseCount('orders', 0);
    }

    public function test_commande_refusee_si_stock_insuffisant(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['stock' => 1]);
        $this->remplirPanier($user, $product->id, 1);
        $product->update(['stock' => 0]);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address_id' => $address->id])
            ->assertStatus(409);

        $this->assertDatabaseCount('orders', 0);
    }

    public function test_code_promo_applique_une_remise(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['price' => 100000, 'stock' => 5]);
        PromoCode::create(['code' => 'PROMO10', 'type' => 'percent', 'value' => 10, 'min_order_amount' => 0, 'is_active' => true]);
        $this->remplirPanier($user, $product->id, 1);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address_id' => $address->id, 'promo_code' => 'PROMO10'])
            ->assertCreated()
            ->assertJsonPath('data.discount', 10000);
    }

    public function test_un_client_ne_voit_pas_la_commande_d_un_autre(): void
    {
        $user = User::factory()->create();
        $order = \App\Models\Order::create([
            'reference' => \App\Models\Order::generateReference(),
            'user_id' => $user->id,
            'status' => \App\Enums\OrderStatus::EnAttente,
            'subtotal' => 100000,
            'discount' => 0,
            'shipping_fee' => 1500,
            'total' => 101500,
            'shipping_address' => ['full_name' => 'Awa', 'phone' => '+226 70000000', 'city' => 'Ouagadougou'],
        ]);

        $autre = User::factory()->create();
        $this->actingAs($autre, 'web')->getJson("/api/v1/orders/{$order->id}")->assertForbidden();
    }

    public function test_adresse_saisie_a_la_commande_est_enregistree_avec_le_numero(): void
    {
        $user = User::factory()->create(['phone' => null]);
        $product = $this->makeProduct(['stock' => 5]);
        $this->remplirPanier($user, $product->id, 1);

        $adresse = ['full_name' => 'Awa Ouedraogo', 'phone' => '+226 70 12 34 56', 'city' => 'Ouagadougou'];
        $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address' => $adresse])->assertCreated();

        $this->assertDatabaseHas('addresses', ['user_id' => $user->id, 'phone' => '+226 70 12 34 56', 'is_default' => true]);
        $this->assertSame('+226 70 12 34 56', $user->fresh()->phone);

        // Même adresse à la commande suivante : pas de doublon
        $this->remplirPanier($user, $product->id, 1);
        $this->actingAs($user, 'web')->postJson('/api/v1/orders', ['address' => $adresse])->assertCreated();
        $this->assertSame(1, $user->addresses()->count());
    }

    public function test_adresse_non_enregistree_si_le_client_refuse(): void
    {
        $user = User::factory()->create();
        $product = $this->makeProduct(['stock' => 5]);
        $this->remplirPanier($user, $product->id, 1);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', [
            'address' => ['full_name' => 'Awa', 'phone' => '+226 70 12 34 56', 'city' => 'Ouagadougou'],
            'save_address' => false,
        ])->assertCreated();

        $this->assertSame(0, $user->addresses()->count());
    }

    public function test_numero_invalide_refuse_a_la_commande(): void
    {
        $user = User::factory()->create();
        $product = $this->makeProduct(['stock' => 5]);
        $this->remplirPanier($user, $product->id, 1);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', [
            'address' => ['full_name' => 'Awa', 'phone' => 'pas un numéro', 'city' => 'Ouagadougou'],
        ])->assertUnprocessable()->assertJsonValidationErrors(['address.phone']);
    }

    public function test_commande_refusee_sans_email_verifie(): void
    {
        $user = User::factory()->unverified()->create();
        $product = $this->makeProduct(['stock' => 5]);
        $this->remplirPanier($user, $product->id, 1);

        $this->actingAs($user, 'web')->postJson('/api/v1/orders', [
            'address' => ['full_name' => 'Awa', 'phone' => '+226 70 12 34 56', 'city' => 'Ouagadougou'],
        ])->assertForbidden();

        $this->assertSame(5, $product->fresh()->stock);
    }

    public function test_nombre_de_commandes_impayees_limite(): void
    {
        [$user, $address] = $this->userWithAddress();
        $product = $this->makeProduct(['stock' => 10]);

        for ($i = 0; $i < OrderService::MAX_PENDING_ORDERS; $i++) {
            $this->remplirPanier($user, $product->id, 1);
            $this->postJson('/api/v1/orders', ['address_id' => $address->id])->assertCreated();
        }

        $this->remplirPanier($user, $product->id, 1);
        $this->postJson('/api/v1/orders', ['address_id' => $address->id])->assertUnprocessable();
        $this->assertSame(10 - OrderService::MAX_PENDING_ORDERS, $product->fresh()->stock);

        // Une commande payée libère une place
        $user->orders()->first()->update(['status' => OrderStatus::Payee]);
        $this->postJson('/api/v1/orders', ['address_id' => $address->id])->assertCreated();
    }
}
