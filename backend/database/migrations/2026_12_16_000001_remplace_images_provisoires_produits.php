<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Remplace les images provisoires (placehold.co) des produits de demonstration
 * par de vraies photos libres (Wikimedia Commons, voir database/data/photos-produits.php).
 * Les photos ajoutees depuis l'admin ne sont jamais touchees.
 */
return new class extends Migration
{
    public function up(): void
    {
        $photos = require database_path('data/photos-produits.php');
        $produits = DB::table('products')->whereIn('slug', array_keys($photos))->pluck('id', 'slug');

        foreach ($produits as $slug => $id) {
            $provisoires = DB::table('product_images')
                ->where('product_id', $id)
                ->where('url_small', 'like', 'https://placehold.co/%');

            // Rien a faire si le produit a deja de vraies photos
            if (! $provisoires->exists()) {
                continue;
            }

            $nom = DB::table('products')->where('id', $id)->value('name');
            $provisoires->delete();

            DB::table('product_images')->insert([
                'product_id' => $id,
                'url_small' => $photos[$slug]['small'],
                'url_medium' => $photos[$slug]['medium'],
                'url_large' => $photos[$slug]['large'],
                'alt' => $nom,
                'position' => 0,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }

    public function down(): void
    {
        // Donnees de demonstration : pas de retour aux images provisoires
    }
};
