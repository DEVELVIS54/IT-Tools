<?php

namespace Database\Seeders;

use App\Enums\UserRole;
use App\Models\Address;
use App\Models\User;
use Illuminate\Database\Seeder;

class UserSeeder extends Seeder
{
    public function run(): void
    {
        $admin = User::query()->create([
            'first_name' => 'Admin',
            'last_name' => 'IT Tools',
            'email' => env('ADMIN_EMAIL', 'admin@ittools.test'),
            'phone' => '+226 00 00 00 01',
            'password' => env('ADMIN_PASSWORD', 'Admin@12345'),
        ]);
        $admin->forceFill(['role' => UserRole::Admin, 'email_verified_at' => now()])->save();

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
}
