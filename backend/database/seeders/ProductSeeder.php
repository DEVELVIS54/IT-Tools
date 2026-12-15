<?php

namespace Database\Seeders;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/** Produits fictifs : 3 par catégorie (prix en FCFA). */
class ProductSeeder extends Seeder
{
    public function run(): void
    {
        $categories = Category::query()->pluck('id', 'slug');
        $photos = require database_path('data/photos-produits.php');
        $brands = Brand::query()->pluck('id', 'name');

        // [catégorie, marque, nom, prix, prix barré, stock, vedette, caractéristiques]
        $products = [
            ['ordinateurs-portables', 'Novatek', 'Novatek Air 14', 425000, 469000, 12, true,
                ['Processeur' => 'Core i5 12e gén.', 'RAM' => '16 Go', 'Stockage' => 'SSD 512 Go', 'Écran' => '14" Full HD', 'Poids' => '1,3 kg']],
            ['ordinateurs-portables', 'Kyron', 'Kyron Strike 15 Gaming', 689000, null, 5, true,
                ['Processeur' => 'Ryzen 7', 'RAM' => '16 Go', 'Stockage' => 'SSD 1 To', 'Carte graphique' => 'RTX 4060 8 Go', 'Écran' => '15,6" 144 Hz']],
            ['ordinateurs-portables', 'Pixelis', 'Pixelis Book 13 Étudiant', 259000, 289000, 20, false,
                ['Processeur' => 'Core i3 12e gén.', 'RAM' => '8 Go', 'Stockage' => 'SSD 256 Go', 'Écran' => '13,3" Full HD', 'Autonomie' => '10 h']],

            ['ordinateurs-de-bureau', 'Orbix', 'Orbix Tower Pro', 545000, null, 6, false,
                ['Processeur' => 'Core i7 13e gén.', 'RAM' => '32 Go', 'Stockage' => 'SSD 1 To', 'Carte graphique' => 'RTX 4060 Ti']],
            ['ordinateurs-de-bureau', 'Novatek', 'Novatek Mini PC N5', 189000, 210000, 15, false,
                ['Processeur' => 'Core i5', 'RAM' => '16 Go', 'Stockage' => 'SSD 512 Go', 'Format' => 'Mini PC 12 x 12 cm']],
            ['ordinateurs-de-bureau', 'Lumio', 'Lumio One 24 Tout-en-un', 398000, null, 4, true,
                ['Processeur' => 'Core i5', 'RAM' => '8 Go', 'Stockage' => 'SSD 512 Go', 'Écran' => '23,8" Full HD tactile']],

            ['composants', 'Kyron', 'Processeur Kyron R7 8 cœurs', 189000, 205000, 10, false,
                ['Cœurs / Threads' => '8 / 16', 'Fréquence' => '3,8 à 5,1 GHz', 'Socket' => 'AM5', 'TDP' => '65 W']],
            ['composants', 'Voltis', 'Mémoire Voltis DDR5 32 Go (2 x 16)', 79000, null, 25, false,
                ['Type' => 'DDR5', 'Capacité' => '32 Go', 'Fréquence' => '5600 MHz', 'Latence' => 'CL36']],
            ['composants', 'Orbix', 'Carte graphique Orbix 8 Go', 315000, 349000, 3, true,
                ['Mémoire' => '8 Go GDDR6', 'Sorties' => 'HDMI 2.1, 3 x DisplayPort', 'Alimentation conseillée' => '550 W']],

            ['peripheriques', 'Zenkey', 'Clavier mécanique Zenkey K87', 39000, 45000, 30, true,
                ['Format' => 'TKL 87 touches', 'Switchs' => 'Rouges linéaires', 'Rétroéclairage' => 'RGB', 'Connexion' => 'USB-C']],
            ['peripheriques', 'Pixelis', 'Écran Pixelis 27" QHD', 165000, null, 8, false,
                ['Taille' => '27"', 'Résolution' => '2560 x 1440', 'Fréquence' => '165 Hz', 'Dalle' => 'IPS']],
            ['peripheriques', 'Voltis', 'Casque Voltis Pulse sans fil', 49000, 59000, 18, false,
                ['Connexion' => 'Bluetooth 5.3 + 2,4 GHz', 'Autonomie' => '40 h', 'Micro' => 'Détachable']],

            ['stockage', 'Sahel Tech', 'Clé USB Sahel Tech 128 Go', 9500, 12000, 60, false,
                ['Capacité' => '128 Go', 'Interface' => 'USB 3.2', 'Lecture' => '150 Mo/s']],
            ['stockage', 'Orbix', 'Disque SSD externe Orbix 1 To', 69000, null, 22, true,
                ['Capacité' => '1 To', 'Interface' => 'USB-C 3.2 Gen 2', 'Lecture' => '1050 Mo/s']],
            ['stockage', 'Novatek', 'Disque dur externe Novatek 2 To', 54000, 59000, 14, false,
                ['Capacité' => '2 To', 'Interface' => 'USB 3.0', 'Format' => '2,5"']],

            ['reseau', 'Lumio', 'Routeur Wi-Fi 6 Lumio AX3000', 59000, 69000, 9, false,
                ['Norme' => 'Wi-Fi 6 (802.11ax)', 'Débit' => '3000 Mb/s', 'Ports' => '4 x Gigabit']],
            ['reseau', 'Sahel Tech', 'Switch Sahel Tech 8 ports Gigabit', 22000, null, 16, false,
                ['Ports' => '8 x Gigabit', 'Boîtier' => 'Métal', 'Alimentation' => 'Externe 12 V']],
            ['reseau', 'Voltis', 'Câble Ethernet Cat6 Voltis 10 m', 6500, null, 80, false,
                ['Catégorie' => 'Cat6', 'Longueur' => '10 m', 'Débit' => '1 Gb/s']],

            ['accessoires', 'Zenkey', 'Sacoche Zenkey 15,6"', 19000, 23000, 35, false,
                ['Compatibilité' => 'Jusqu\'à 15,6"', 'Matière' => 'Polyester déperlant', 'Poches' => '4']],
            ['accessoires', 'Voltis', 'Chargeur Voltis USB-C 65 W GaN', 24000, null, 28, true,
                ['Puissance' => '65 W', 'Ports' => '2 x USB-C, 1 x USB-A', 'Technologie' => 'GaN']],
            ['accessoires', 'Sahel Tech', 'Câble USB-C vers USB-C 2 m', 4500, 6000, 90, false,
                ['Longueur' => '2 m', 'Puissance' => '100 W', 'Données' => '480 Mb/s']],

            ['telephones-et-tablettes', 'Pixelis', 'Smartphone Pixelis S9 128 Go', 189000, 215000, 11, true,
                ['Écran' => '6,5" AMOLED', 'Stockage' => '128 Go', 'RAM' => '8 Go', 'Batterie' => '5000 mAh']],
            ['telephones-et-tablettes', 'Lumio', 'Tablette Lumio Tab 11', 149000, null, 7, false,
                ['Écran' => '11" 2K', 'Stockage' => '128 Go', 'RAM' => '6 Go', 'Batterie' => '8000 mAh']],
            ['telephones-et-tablettes', 'Kyron', 'Smartphone Kyron A5 64 Go', 79000, 89000, 2, false,
                ['Écran' => '6,6" HD+', 'Stockage' => '64 Go', 'RAM' => '4 Go', 'Batterie' => '5000 mAh']],
        ];

        foreach ($products as $i => [$category, $brand, $name, $price, $compare, $stock, $featured, $specs]) {
            $product = Product::query()->create([
                'category_id' => $categories[$category],
                'brand_id' => $brands[$brand],
                'name' => $name,
                'slug' => Str::slug($name),
                'sku' => 'ITT-'.str_pad((string) ($i + 1), 5, '0', STR_PAD_LEFT),
                'short_description' => "$name : produit fictif de démonstration.",
                'description' => "$name de la marque $brand. Produit fictif utilisé pour la démonstration du site IT Tools.",
                'price' => $price,
                'compare_at_price' => $compare,
                'stock' => $stock,
                'low_stock_threshold' => 5,
                'specs' => $specs,
                'is_featured' => $featured,
                'is_active' => true,
            ]);

            // Vraie photo libre (Wikimedia Commons) si disponible, sinon image provisoire
            $photo = $photos[$product->slug] ?? null;
            if ($photo) {
                ProductImage::query()->create([
                    'product_id' => $product->id,
                    'url_small' => $photo['small'],
                    'url_medium' => $photo['medium'],
                    'url_large' => $photo['large'],
                    'alt' => $name,
                    'position' => 0,
                ]);

                continue;
            }

            $text = urlencode($brand);
            foreach ([0, 1, 2] as $position) {
                ProductImage::query()->create([
                    'product_id' => $product->id,
                    'url_small' => "https://placehold.co/400x400/F6F8F7/146C3C/png?text=$text",
                    'url_medium' => "https://placehold.co/800x800/F6F8F7/146C3C/png?text=$text",
                    'url_large' => "https://placehold.co/1600x1600/F6F8F7/146C3C/png?text=$text",
                    'alt' => "$brand $name",
                    'position' => $position,
                ]);
            }
        }
    }
}
