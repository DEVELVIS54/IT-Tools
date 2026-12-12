<?php

namespace Tests\Feature\Admin;

use App\Enums\OrderStatus;
use App\Models\Brand;
use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use App\Notifications\OrderStatusNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class AdminManagementTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200']]);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
        $this->admin = User::factory()->admin()->create();
    }

    private function makeOrder(string $status, int $total = 100000, array $extra = []): Order
    {
        $client = User::factory()->create();
        $product = $this->makeProduct();
        $order = Order::create(array_merge([
            'reference' => Order::generateReference(),
            'user_id' => $client->id,
            'status' => $status,
            'subtotal' => $total, 'discount' => 0, 'shipping_fee' => 0, 'total' => $total,
            'shipping_address' => ['full_name' => 'A', 'phone' => 'x', 'city' => 'Ouaga'],
            'paid_at' => in_array($status, ['payee', 'expediee', 'livree'], true) ? now() : null,
        ], $extra));
        $order->items()->create([
            'product_id' => $product->id, 'product_name' => $product->name, 'product_sku' => $product->sku,
            'unit_price' => $total, 'quantity' => 2, 'line_total' => $total,
        ]);

        return $order;
    }

    private function makeProduct(int $stock = 10): Product
    {
        static $n = 0;
        $n++;
        $c = Category::firstOrCreate(['slug' => 'cat'], ['name' => 'Cat']);
        $b = Brand::firstOrCreate(['slug' => 'marque'], ['name' => 'Marque']);

        return Product::create([
            'category_id' => $c->id, 'brand_id' => $b->id, 'name' => "P{$n}", 'slug' => "p{$n}",
            'sku' => "SKU{$n}", 'price' => 50000, 'stock' => $stock, 'is_active' => true,
        ]);
    }

    public function test_un_client_n_accede_pas_au_tableau_de_bord(): void
    {
        $client = User::factory()->create();
        $this->actingAs($client, 'web')->getJson('/api/v1/admin/dashboard')->assertForbidden();
    }

    public function test_tableau_de_bord_renvoie_les_indicateurs(): void
    {
        $this->makeOrder(OrderStatus::Payee->value, 200000);
        $this->makeOrder(OrderStatus::EnAttente->value, 50000);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/dashboard')
            ->assertOk()
            ->assertJsonPath('data.today_sales', 200000)
            ->assertJsonPath('data.pending_orders', 1)
            ->assertJsonStructure(['data' => ['sales_chart', 'top_products', 'recent_orders', 'low_stock', 'out_of_stock']]);
    }

    public function test_liste_et_filtre_des_commandes(): void
    {
        $this->makeOrder(OrderStatus::Payee->value);
        $this->makeOrder(OrderStatus::EnAttente->value);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/orders')
            ->assertOk()->assertJsonPath('data.pagination.total', 2);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/orders?status=payee')
            ->assertOk()->assertJsonPath('data.pagination.total', 1);
    }

    public function test_admin_marque_une_commande_expediee_et_notifie(): void
    {
        Notification::fake();
        $order = $this->makeOrder(OrderStatus::Payee->value);

        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/orders/{$order->id}/status", ['status' => 'expediee'])
            ->assertOk()->assertJsonPath('data.status', 'expediee');

        $this->assertNotNull($order->fresh()->shipped_at);
        Notification::assertSentTo($order->user, OrderStatusNotification::class);
    }

    public function test_transition_de_statut_invalide_refusee(): void
    {
        $order = $this->makeOrder(OrderStatus::EnAttente->value);

        // en_attente -> livree n'est pas autorise
        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/orders/{$order->id}/status", ['status' => 'livree'])
            ->assertStatus(422);
    }

    public function test_annulation_admin_libere_le_stock(): void
    {
        Notification::fake();
        $order = $this->makeOrder(OrderStatus::Payee->value);
        $product = $order->items->first()->product;
        $stock = $product->stock;

        $this->actingAs($this->admin, 'web')
            ->patchJson("/api/v1/admin/orders/{$order->id}/status", ['status' => 'annulee', 'reason' => 'Rupture'])
            ->assertOk();

        $this->assertSame($stock + 2, $product->fresh()->stock);
    }

    public function test_liste_des_clients(): void
    {
        User::factory()->count(3)->create();

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/customers')
            ->assertOk()
            ->assertJsonPath('data.pagination.total', 3); // l'admin lui-meme est exclu
    }

    public function test_blocage_et_deblocage_d_un_client(): void
    {
        $client = User::factory()->create();

        $this->actingAs($this->admin, 'web')->patchJson("/api/v1/admin/customers/{$client->id}/block")
            ->assertOk()->assertJsonPath('data.is_blocked', true);
        $this->assertTrue($client->fresh()->is_blocked);

        $this->actingAs($this->admin, 'web')->patchJson("/api/v1/admin/customers/{$client->id}/block")
            ->assertOk()->assertJsonPath('data.is_blocked', false);
    }

    public function test_impossible_de_bloquer_un_admin(): void
    {
        $autreAdmin = User::factory()->admin()->create();
        $this->actingAs($this->admin, 'web')->patchJson("/api/v1/admin/customers/{$autreAdmin->id}/block")
            ->assertStatus(422);
    }

    public function test_liste_des_paiements(): void
    {
        $order = $this->makeOrder(OrderStatus::Payee->value);
        $order->payment()->create([
            'provider' => 'fake', 'fedapay_transaction_id' => 'TX1', 'amount' => $order->total,
            'currency' => 'XOF', 'status' => 'approved', 'paid_at' => now(),
        ]);

        $this->actingAs($this->admin, 'web')->getJson('/api/v1/admin/payments')
            ->assertOk()
            ->assertJsonPath('data.items.0.transaction_id', 'TX1')
            ->assertJsonPath('data.items.0.status', 'approved');
    }
}
