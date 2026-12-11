<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\Schema;
use MongoDB\Laravel\Schema\Blueprint;

return new class extends Migration
{
    protected $connection = 'mongodb';

    public function up(): void
    {
        // table() crée la collection si besoin : migration rejouable sans erreur
        Schema::connection('mongodb')->table('navigation_events', function (Blueprint $collection) {
            $collection->index('visitor_id');
            $collection->index('user_id');
            $collection->index('product_id');
            $collection->index('type');
            // Suppression automatique après 6 mois (cahier des charges, section 12)
            $collection->expire('created_at', 60 * 60 * 24 * 180);
        });
    }

    public function down(): void
    {
        Schema::connection('mongodb')->dropIfExists('navigation_events');
    }
};
