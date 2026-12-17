<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Remplace les produits fictifs de demonstration (Novatek, Kyron...) par de vrais
 * modeles de grandes marques, avec photos detourees servies par le front
 * (frontend/public/produits). Les produits gardent leur id : paniers, favoris et
 * commandes restent valides. Les photos ajoutees depuis l'admin ne sont jamais touchees.
 */
return new class extends Migration
{
    public function up(): void
    {
        $catalogue = require database_path('data/catalogue-vitrine.php');
        $maintenant = now();

        foreach ($catalogue as $ancienSlug => $p) {
            $produit = DB::table('products')->whereIn('slug', [$ancienSlug, $p['slug']])->first();
            if (! $produit) {
                continue;
            }

            $marqueId = DB::table('brands')->where('name', $p['marque'])->value('id');
            if (! $marqueId) {
                $marqueId = DB::table('brands')->insertGetId([
                    'name' => $p['marque'],
                    'slug' => Str::slug($p['marque']),
                    'created_at' => $maintenant,
                    'updated_at' => $maintenant,
                ]);
            }

            DB::table('products')->where('id', $produit->id)->update([
                'name' => $p['nom'],
                'slug' => $p['slug'],
                'brand_id' => $marqueId,
                'short_description' => $p['resume'],
                'description' => $p['resume'].' Produit présenté sur IT Tools, site de démonstration (projet portfolio).',
                'price' => $p['prix'],
                'compare_at_price' => $p['prix_barre'],
                'specs' => json_encode($p['caracteristiques'], JSON_UNESCAPED_UNICODE),
                'is_featured' => $p['vedette'],
                'updated_at' => $maintenant,
            ]);

            // Photos de demonstration (Wikimedia, placehold.co) remplacees par la photo detouree
            $demo = DB::table('product_images')->where('product_id', $produit->id)
                ->where(fn ($q) => $q->where('url_small', 'like', 'https://placehold.co/%')
                    ->orWhere('url_small', 'like', 'https://thumb.wikimedia.org/%')
                    ->orWhere('url_small', 'like', 'https://upload.wikimedia.org/%')
                    ->orWhere('url_small', 'like', '/produits/%'));
            $autres = DB::table('product_images')->where('product_id', $produit->id)->count() - (clone $demo)->count();
            $demo->delete();

            if ($autres === 0) {
                DB::table('product_images')->insert([
                    'product_id' => $produit->id,
                    'url_small' => $p['image']['small'],
                    'url_medium' => $p['image']['medium'],
                    'url_large' => $p['image']['large'],
                    'alt' => $p['nom'],
                    'position' => 0,
                    'created_at' => $maintenant,
                    'updated_at' => $maintenant,
                ]);
            }
        }

        // Marques fictives devenues vides
        $fictives = ['Novatek', 'Kyron', 'Voltis', 'Pixelis', 'Lumio', 'Orbix', 'Sahel Tech', 'Zenkey'];
        DB::table('brands')->whereIn('name', $fictives)
            ->whereNotExists(fn ($q) => $q->select(DB::raw(1))->from('products')->whereColumn('products.brand_id', 'brands.id'))
            ->delete();
    }

    public function down(): void
    {
        // Donnees de demonstration : pas de retour aux produits fictifs
    }
};
