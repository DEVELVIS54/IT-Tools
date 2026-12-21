<?php

namespace Database\Seeders;

use App\Enums\UserRole;
use App\Models\Address;
use App\Models\User;
use Illuminate\Database\Seeder;

class UserSeeder extends Seeder
{
    /** Identifiants de développement local : publics, donc interdits en production. */
    public const DEFAULT_ADMIN_EMAIL = 'admin@ittools.test';

    public const DEFAULT_ADMIN_PASSWORD = 'Admin@12345';

    public function run(): void
    {
        $this->createAdmin();

        $client = User::query()->create([
            'first_name' => 'Awa',
            'last_name' => 'Ouédraogo',
            'email' => 'client@ittools.test',
            'phone' => '+226 00 00 00 02',
            'password' => 'Client@12345',
        ]);
        $client->forceFill(['email_verified_at' => now()])->save();

        Address::query()->create([
            'user_id' => $client->id,
            'label' => 'Maison',
            'full_name' => 'Awa Ouédraogo',
            'phone' => '+226 00 00 00 02',
            'city' => 'Ouagadougou',
            'district' => 'Ouaga 2000',
            'street' => 'Rue [à compléter]',
            'details' => 'Portail vert',
            'is_default' => true,
        ]);

        User::factory()->count(8)->create();
    }

    private function createAdmin(): void
    {
        $email = (string) env('ADMIN_EMAIL', '');
        $password = (string) env('ADMIN_PASSWORD', '');

        if (app()->isProduction() && ($email === '' || $password === '' || $password === self::DEFAULT_ADMIN_PASSWORD)) {
            // Le dépôt est public : jamais d'admin avec un mot de passe connu de tous.
            $this->command?->warn('ADMIN_EMAIL / ADMIN_PASSWORD absents ou par défaut : compte admin non créé.');

            return;
        }

        $admin = User::query()->create([
            'first_name' => 'Admin',
            'last_name' => 'IT Tools',
            'email' => $email !== '' ? $email : self::DEFAULT_ADMIN_EMAIL,
            'phone' => '+226 00 00 00 01',
            'password' => $password !== '' ? $password : self::DEFAULT_ADMIN_PASSWORD,
        ]);
        $admin->forceFill(['role' => UserRole::Admin, 'email_verified_at' => now()])->save();
    }
}
