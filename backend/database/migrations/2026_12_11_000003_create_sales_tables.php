<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('promo_codes', function (Blueprint $table) {
            $table->id();
            $table->string('code', 40)->unique();
            $table->enum('type', ['percent', 'fixed']);
            $table->unsignedInteger('value');                    // % ou FCFA
            $table->unsignedInteger('min_order_amount')->default(0);
            $table->unsignedInteger('max_uses')->nullable();
            $table->unsignedInteger('used_count')->default(0);
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('reference', 30)->unique();
            $table->foreignId('user_id')->constrained()->restrictOnDelete();
            $table->enum('status', ['en_attente', 'payee', 'expediee', 'livree', 'annulee'])
                ->default('en_attente');
            $table->unsignedInteger('subtotal');
            $table->unsignedInteger('discount')->default(0);
            $table->unsignedInteger('shipping_fee')->default(0);
            $table->unsignedInteger('total');
            $table->foreignId('promo_code_id')->nullable()->constrained()->nullOnDelete();
            $table->json('shipping_address');                    // copie figée de l'adresse
            $table->string('cancel_reason', 255)->nullable();
            $table->timestamp('paid_at')->nullable();
            $table->timestamp('shipped_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'created_at']);
            $table->index(['status', 'created_at']);
        });

        Schema::create('order_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->constrained()->restrictOnDelete();
            $table->string('product_name', 200);  // copie du nom
            $table->string('product_sku', 60);
            $table->unsignedInteger('unit_price'); // copie du prix au moment de l'achat
            $table->unsignedSmallInteger('quantity');
            $table->unsignedInteger('line_total');
            $table->timestamps();
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->unique()->constrained()->cascadeOnDelete(); // 1 transaction par commande
            $table->string('provider', 30)->default('fedapay');
            $table->string('fedapay_transaction_id', 60)->nullable()->unique();
            $table->enum('method', ['orange_money', 'moov_money', 'card'])->nullable();
            $table->unsignedInteger('amount');
            $table->string('currency', 3)->default('XOF');
            $table->enum('status', ['pending', 'approved', 'declined', 'canceled', 'refunded'])
                ->default('pending')->index();
            $table->json('payload')->nullable();   // dernière réponse FedaPay (sans secret)
            $table->timestamp('paid_at')->nullable();
            $table->timestamps();
        });

        Schema::create('idempotency_keys', function (Blueprint $table) {
            $table->id();
            $table->uuid('key');
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('route', 120);
            $table->char('request_hash', 64);      // sha256 du corps de la requête
            $table->unsignedSmallInteger('response_status')->nullable();
            $table->longText('response_body')->nullable();
            $table->timestamp('expires_at')->index();
            $table->timestamps();

            $table->unique(['key', 'user_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('idempotency_keys');
        Schema::dropIfExists('payments');
        Schema::dropIfExists('order_items');
        Schema::dropIfExists('orders');
        Schema::dropIfExists('promo_codes');
    }
};
