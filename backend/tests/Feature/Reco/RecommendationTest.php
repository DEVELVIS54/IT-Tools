<?php

namespace Tests\Feature\Reco;

use App\Enums\OrderStatus;
use App\Models\Brand;
use App\Models\Category;
use App\Models\NavigationEvent;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RecommendationTest extends TestCase
{
    use RefreshDatabase;

    private Category $category;

    private Brand $brand;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Accept' => 'application/json']);
        // MongoDB n'est pas rafraichi par RefreshDatabase : on nettoie la collection
        rescue(fn () => NavigationEvent::query()->delete());

        $this->category = Category::create(['name' => 'Périphériques', 'slug' => 'peripheriques']);
        $this->brand = Brand::create(['name' => 'Zenkey', 'slug' => 'zenkey']);
    }

    private function product(string $slug): Product
    {
        return Product::create([
            'category_id' => $this->category->id, 'brand_id' => $this->brand->id,
            'name' => ucfirst($slug), 'slug' => $slug, 'sku' => strtoupper($slug),
            'price' => 50000, 'stock' => 10, 'is_active' => true,
        ]);
    }

    private function paidOrderWith(array $productIds): void
    {
        $user = User::factory()->create();
        $order = Order::create([
            'reference' => Order::generateReference(), 'user_id' => $user->id,
            'status' => OrderStatus::Payee->value, 'subtotal' => 100000, 'discount' => 0,
            'shipping_fee' => 0, 'total' => 100000, 'shipping_address' => ['full_name' => 'A', 'phone' => 'x', 'city' => 'O'],
            'paid_at' => now(),
        ]);
        foreach ($productIds as $pid) {
            $order->items()->create([
                'product_id' => $pid, 'product_name' => 'P', 'product_sku' => 'S',
                'unit_price' => 50000, 'quantity' => 1, 'line_total' => 50000,
            ]);
        }
    }

    public function test_souvent_achetes_ensemble(): void
    {
        $clavier = $this->product('clavier');
        $souris = $this->product('souris');
        $tapis = $this->product('tapis');
        $autre = $this->product('ecran');

        // clavier + souris achetés ensemble 2 fois, clavier + tapis 1 fois
        $this->paidOrderWith([$clavier->id, $souris->id]);
        $this->paidOrderWith([$clavier->id, $souris->id]);
        $this->paidOrderWith([$clavier->id, $tapis->id]);

        $response = $this->getJson('/api/v1/products/clavier/related')->assertOk();
        $slugs = collect($response->json('data'))->pluck('slug');

        $this->assertSame('souris', $slugs->first()); // le plus fréquent en tête
        $this->assertTrue($slugs->contains('tapis'));
        $this->assertFalse($slugs->contains('clavier')); // pas lui-même
    }

    public function test_related_complete_avec_la_meme_categorie(): void
    {
        $this->product('produit-a');
        $this->product('produit-b');

        // Aucun achat : on complète avec la même catégorie
        $this->getJson('/api/v1/products/produit-a/related')
            ->assertOk()
            ->assertJsonPath('data.0.slug', 'produit-b');
    }

    public function test_suggestions_de_recherche(): void
    {
        $this->product('clavier-mecanique');
        $this->product('souris-gamer');

        $this->getJson('/api/v1/search/suggestions?q=clav')
            ->assertOk()
            ->assertJsonPath('data.products.0.slug', 'clavier-mecanique')
            ->assertJsonCount(0, 'data.categories'); // aucune categorie ne matche "clav"
    }

    public function test_suggestions_ignore_les_termes_trop_courts(): void
    {
        $this->getJson('/api/v1/search/suggestions?q=a')
            ->assertOk()
            ->assertJsonCount(0, 'data.products');
    }

    public function test_recommandations_par_defaut_sur_produits_en_avant(): void
    {
        $this->product('normal');
        $vedette = $this->product('vedette');
        $vedette->update(['is_featured' => true]);

        $this->getJson('/api/v1/recommendations')
            ->assertOk()
            ->assertJsonPath('data.0.slug', 'vedette');
    }

    public function test_enregistrement_d_un_evenement_de_navigation(): void
    {
        $produit = $this->product('clavier');

        $response = $this->postJson('/api/v1/events', ['type' => 'view_product', 'product_id' => $produit->id])
            ->assertStatus(202);
        $response->assertCookie('itt_visitor');

        $count = rescue(fn () => NavigationEvent::query()->where('product_id', $produit->id)->count(), 0, false);
        $this->assertSame(1, $count);
    }

    public function test_recommandations_personnalisees_selon_l_historique(): void
    {
        $vise = $this->product('dans-categorie');
        // Une autre categorie avec un produit a NE PAS recommander en priorite
        $autreCat = Category::create(['name' => 'Stockage', 'slug' => 'stockage']);
        Product::create([
            'category_id' => $autreCat->id, 'brand_id' => $this->brand->id,
            'name' => 'Cle USB', 'slug' => 'cle-usb', 'sku' => 'USB', 'price' => 9000, 'stock' => 5, 'is_active' => true,
        ]);

        // Le visiteur a consulte la categorie "peripheriques"
        rescue(fn () => NavigationEvent::create([
            'visitor_id' => 'visiteur-test', 'type' => 'view_category', 'category_id' => $this->category->id,
        ]));

        $response = $this->withCredentials()->withUnencryptedCookie('itt_visitor', 'visiteur-test')
            ->getJson('/api/v1/recommendations')
            ->assertOk();

        $slugs = collect($response->json('data'))->pluck('slug');
        $this->assertTrue($slugs->contains('dans-categorie'));
        $this->assertFalse($slugs->contains('cle-usb'));
    }
}
