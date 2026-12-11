<?php

namespace Tests\Feature\Payment;

use App\Enums\OrderStatus;
use App\Enums\PaymentStatus;
use App\Models\Brand;
use App\Models\Category;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\User;
use App\Notifications\PaymentConfirmedNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class PaymentTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200'], 'fedapay.driver' => 'fake', 'ittools.frontend_url' => 'http://localhost:4200']);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    private function makeOrder(User $user, int $total = 101500): Order
    {
        $category = Category::firstOrCreate(['slug' => 'cat'], ['name' => 'Cat']);
        $brand = Brand::firstOrCreate(['slug' => 'marque'], ['name' => 'Marque']);
        $product = Product::create([
            'category_id' => $category->id, 'brand_id' => $brand->id,
            'name' => 'Produit', 'slug' => 'produit-'.uniqid(), 'sku' => 'SKU-'.uniqid(),
            'price' => 100000, 'stock' => 10, 'is_active' => true,
        ]);
        $order = Order::create([
            'reference' => Order::generateReference(),
            'user_id' => $user->id,
            'status' => OrderStatus::EnAttente,
            'subtotal' => 100000, 'discount' => 0, 'shipping_fee' => 1500, 'total' => $total,
            'shipping_address' => ['full_name' => 'Awa', 'phone' => 'x', 'city' => 'Ouaga'],
        ]);
        $order->items()->create([
            'product_id' => $product->id, 'product_name' => 'Produit', 'product_sku' => $product->sku,
            'unit_price' => 100000, 'quantity' => 1, 'line_total' => 100000,
        ]);

        return $order;
    }

    public function test_initialisation_du_paiement_cree_une_transaction(): void
    {
        $user = User::factory()->create();
        $order = $this->makeOrder($user);

        $this->actingAs($user, 'web')->postJson("/api/v1/orders/{$order->id}/pay")
            ->assertOk()
            ->assertJsonStructure(['data' => ['transaction_id', 'payment_url']]);

        $this->assertDatabaseHas('payments', ['order_id' => $order->id, 'status' => 'pending']);
    }

    public function test_un_client_ne_paie_pas_la_commande_d_un_autre(): void
    {
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $autre = User::factory()->create();

        $this->actingAs($autre, 'web')->postJson("/api/v1/orders/{$order->id}/pay")->assertForbidden();
    }

    public function test_webhook_approuve_passe_la_commande_en_payee_et_envoie_l_email(): void
    {
        Notification::fake();
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $txId = $this->actingAs($user, 'web')->postJson("/api/v1/orders/{$order->id}/pay")->json('data.transaction_id');

        $this->postJson('/api/v1/webhooks/fedapay', ['transaction_id' => $txId, 'status' => 'approved'])
            ->assertOk();

        $this->assertSame(OrderStatus::Payee, $order->fresh()->status);
        $this->assertSame(PaymentStatus::Approved, Payment::where('fedapay_transaction_id', $txId)->first()->status);
        Notification::assertSentTo($user, PaymentConfirmedNotification::class);
    }

    public function test_webhook_idempotent(): void
    {
        Notification::fake();
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $txId = $this->actingAs($user, 'web')->postJson("/api/v1/orders/{$order->id}/pay")->json('data.transaction_id');

        $this->postJson('/api/v1/webhooks/fedapay', ['transaction_id' => $txId, 'status' => 'approved'])->assertOk();
        $this->postJson('/api/v1/webhooks/fedapay', ['transaction_id' => $txId, 'status' => 'approved'])->assertOk();

        $this->assertSame(OrderStatus::Payee, $order->fresh()->status);
        Notification::assertSentTimes(PaymentConfirmedNotification::class, 1);
    }

    public function test_webhook_refuse_laisse_la_commande_en_attente(): void
    {
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $txId = $this->actingAs($user, 'web')->postJson("/api/v1/orders/{$order->id}/pay")->json('data.transaction_id');

        $this->postJson('/api/v1/webhooks/fedapay', ['transaction_id' => $txId, 'status' => 'declined'])->assertOk();

        $this->assertSame(OrderStatus::EnAttente, $order->fresh()->status);
        $this->assertSame(PaymentStatus::Declined, Payment::where('fedapay_transaction_id', $txId)->first()->status);
    }

    public function test_webhook_transaction_inconnue_ne_casse_rien(): void
    {
        $this->postJson('/api/v1/webhooks/fedapay', ['transaction_id' => 'INCONNU', 'status' => 'approved'])
            ->assertOk();
    }

    public function test_paiement_refuse_si_commande_deja_payee(): void
    {
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $order->update(['status' => OrderStatus::Payee]);

        $this->actingAs($user, 'web')->postJson("/api/v1/orders/{$order->id}/pay")->assertStatus(422);
    }

    public function test_annulation_des_commandes_non_payees_libere_le_stock(): void
    {
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $product = $order->items->first()->product;
        $stockAvant = $product->stock;
        // Rendre la commande "ancienne"
        $order->forceFill(['created_at' => now()->subHour()])->save();

        $this->artisan('orders:cancel-stale')->assertSuccessful();

        $this->assertSame(OrderStatus::Annulee, $order->fresh()->status);
        $this->assertSame($stockAvant + 1, $product->fresh()->stock);
    }
}
