<?php

namespace Database\Seeders;

use App\Models\Category;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class CategorySeeder extends Seeder
{
    public function run(): void
    {
        $categories = [
            ['Ordinateurs portables', 'PC portables pour les études, le travail et le jeu'],
            ['Ordinateurs de bureau', 'Tours, mini PC et tout-en-un'],
            ['Composants', 'Processeurs, mémoire RAM, disques et cartes graphiques'],
            ['Périphériques', 'Claviers, souris, écrans et casques'],
            ['Stockage', 'Clés USB et disques externes'],
            ['Réseau', 'Routeurs, câbles et switchs'],
            ['Accessoires', 'Sacoches, chargeurs et câbles'],
            ['Téléphones et tablettes', 'Smartphones et tablettes'],
        ];

        foreach ($categories as $i => [$name, $description]) {
            Category::query()->create([
                'name' => $name,
                'slug' => Str::slug($name),
                'description' => $description,
                'image_url' => 'https://placehold.co/600x600/EAF2ED/146C3C/png?text='.urlencode($name),
                'position' => $i + 1,
                'is_active' => true,
            ]);
        }
    }
}
