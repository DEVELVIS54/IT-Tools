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
use Illuminate\Http\Request;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Illuminate\Support\Facades\Notification;
use App\Contracts\PaymentGateway;
use App\Services\Payment\FakePaymentGateway;
use App\Services\Payment\FedaPayGateway;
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

    /** Passerelle FedaPay simulée : verify() renvoie le statut voulu. */
    private function fedapayRepondant(string $status): void
    {
        $this->app->instance(PaymentGateway::class, new class($status) extends FakePaymentGateway
        {
            public int $appels = 0;

            public function __construct(private readonly string $status) {}

            public function verify(string $transactionId): string
            {
                $this->appels++;

                return $this->status;
            }
        });
    }

    private function paiementFedapayEnAttente(Order $order): Payment
    {
        return Payment::create([
            'order_id' => $order->id, 'provider' => 'fedapay', 'fedapay_transaction_id' => '123456',
            'amount' => $order->total, 'currency' => 'XOF', 'status' => PaymentStatus::Pending,
        ]);
    }

    public function test_retour_client_verifie_fedapay_sans_attendre_le_webhook(): void
    {
        Notification::fake();
        $this->fedapayRepondant('approved');
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $this->paiementFedapayEnAttente($order);

        $this->actingAs($user, 'web')->getJson("/api/v1/orders/{$order->id}/payment-status")
            ->assertOk()
            ->assertJsonPath('data.order_status', 'payee')
            ->assertJsonPath('data.payment_status', 'approved');

        Notification::assertSentTo($user, PaymentConfirmedNotification::class);
    }

    public function test_retour_client_paiement_refuse_chez_fedapay(): void
    {
        $this->fedapayRepondant('declined');
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $this->paiementFedapayEnAttente($order);

        $this->actingAs($user, 'web')->getJson("/api/v1/orders/{$order->id}/payment-status")
            ->assertOk()
            ->assertJsonPath('data.order_status', 'en_attente')
            ->assertJsonPath('data.payment_status', 'declined');
    }

    public function test_statut_simule_ne_s_approuve_pas_tout_seul(): void
    {
        $user = User::factory()->create();
        $order = $this->makeOrder($user);
        $this->actingAs($user, 'web')->postJson("/api/v1/orders/{$order->id}/pay")->assertOk();

        $this->getJson("/api/v1/orders/{$order->id}/payment-status")
            ->assertJsonPath('data.payment_status', 'pending');
    }

    /* ---------- Webhook FedaPay : signature et revérification ---------- */

    /** Passerelle FedaPay réelle, sauf verify() qui répond sans appeler l'API. */
    private function fedapayReel(string $statutChezFedapay): void
    {
        config(['fedapay.secret_key' => 'sk_sandbox_test']);
        $this->app->instance(PaymentGateway::class, new class($statutChezFedapay) extends FedaPayGateway
        {
            public function __construct(private readonly string $status)
            {
                parent::__construct();
            }

            public function verify(string $transactionId): string
            {
                return $this->status;
            }
        });
    }

    private function envoyerWebhookSigne(string $secret, string $status = 'approved')
    {
        $payload = json_encode(['name' => 'transaction.'.$status, 'entity' => ['id' => 123456, 'status' => $status]]);
        $timestamp = time();
        $signature = hash_hmac('sha256', "{$timestamp}.{$payload}", $secret);

        return $this->call('POST', '/api/v1/webhooks/fedapay', [], [], [], [
            'CONTENT_TYPE' => 'application/json',
            'HTTP_ACCEPT' => 'application/json',
            'HTTP_X_FEDAPAY_SIGNATURE' => "t={$timestamp},s={$signature}",
        ], $payload);
    }

    public function test_webhook_refuse_quand_le_secret_n_est_pas_configure(): void
    {
        config(['fedapay.webhook_secret' => '']);
        $this->fedapayReel('approved');
        $order = $this->makeOrder(User::factory()->create());
        $this->paiementFedapayEnAttente($order);

        // Signature fabriquée avec une clé vide : c'est l'attaque à bloquer
        $this->envoyerWebhookSigne('')->assertStatus(400);

        $this->assertSame(OrderStatus::EnAttente, $order->fresh()->status);
    }

    public function test_webhook_mal_signe_est_refuse(): void
    {
        config(['fedapay.webhook_secret' => 'wh_sandbox_secret']);
        $this->fedapayReel('approved');
        $order = $this->makeOrder(User::factory()->create());
        $this->paiementFedapayEnAttente($order);

        $this->envoyerWebhookSigne('mauvais_secret')->assertStatus(400);

        $this->assertSame(OrderStatus::EnAttente, $order->fresh()->status);
    }

    public function test_webhook_signe_mais_statut_reverifie_chez_fedapay(): void
    {
        config(['fedapay.webhook_secret' => 'wh_sandbox_secret']);
        $this->fedapayReel('declined');
        $order = $this->makeOrder(User::factory()->create());
        $this->paiementFedapayEnAttente($order);

        // Le message dit « approved » mais FedaPay répond « declined »
        $this->envoyerWebhookSigne('wh_sandbox_secret', 'approved')->assertOk();

        $this->assertSame(OrderStatus::EnAttente, $order->fresh()->status);
    }

    public function test_webhook_signe_et_confirme_passe_la_commande_en_payee(): void
    {
        Notification::fake();
        config(['fedapay.webhook_secret' => 'wh_sandbox_secret']);
        $this->fedapayReel('approved');
        $order = $this->makeOrder(User::factory()->create());
        $this->paiementFedapayEnAttente($order);

        $this->envoyerWebhookSigne('wh_sandbox_secret')->assertOk();

        $this->assertSame(OrderStatus::Payee, $order->fresh()->status);
    }

    public function test_passerelle_simulee_inactive_en_production(): void
    {
        $order = $this->makeOrder(User::factory()->create());
        $gateway = new FakePaymentGateway;
        $webhook = Request::create('/api/v1/webhooks/fedapay', 'POST', ['transaction_id' => 'FAKE-X', 'status' => 'approved']);
        $this->assertNotNull($gateway->parseWebhook($webhook));

        $this->app['env'] = 'production';

        // Webhook non signé ignoré, et pas de paiement simulé possible
        $this->assertNull($gateway->parseWebhook($webhook));
        try {
            $gateway->createTransaction($order);
            $this->fail('Le paiement simulé ne doit pas être possible en production.');
        } catch (HttpException $e) {
            $this->assertSame(503, $e->getStatusCode());
        }
    }
}
