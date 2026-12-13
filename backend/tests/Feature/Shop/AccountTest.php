<?php

namespace Tests\Feature\Shop;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;

class AccountTest extends ShopTestCase
{
    use RefreshDatabase;

    public function test_ajout_et_adresse_par_defaut(): void
    {
        $user = User::factory()->create();
        $this->actingAs($user, 'web');

        $this->postJson('/api/v1/addresses', [
            'full_name' => 'Awa Ouédraogo', 'phone' => '+226 70000000', 'city' => 'Ouagadougou',
        ])->assertCreated()->assertJsonPath('data.is_default', true);

        $this->postJson('/api/v1/addresses', [
            'full_name' => 'Bureau', 'phone' => '+226 71000000', 'city' => 'Bobo', 'is_default' => true,
        ])->assertCreated();

        // Une seule adresse par défaut
        $this->assertSame(1, $user->addresses()->where('is_default', true)->count());
    }

    public function test_un_client_ne_modifie_pas_l_adresse_d_un_autre(): void
    {
        $user = User::factory()->create();
        $autre = User::factory()->create();
        $address = $autre->addresses()->create([
            'full_name' => 'X', 'phone' => '+226 70000000', 'city' => 'Ouaga', 'is_default' => true,
        ]);

        $this->actingAs($user, 'web')->putJson("/api/v1/addresses/{$address->id}", [
            'full_name' => 'Pirate', 'phone' => '+226 70000000', 'city' => 'Ouaga',
        ])->assertForbidden();
    }

    public function test_mise_a_jour_du_profil(): void
    {
        $user = User::factory()->create(['first_name' => 'Ancien']);

        $this->actingAs($user, 'web')->putJson('/api/v1/profile', [
            'first_name' => 'Nouveau', 'last_name' => 'Nom', 'email' => $user->email, 'phone' => '+226 70000000',
        ])->assertOk()->assertJsonPath('data.first_name', 'Nouveau');
    }

    public function test_changement_de_mot_de_passe_exige_l_actuel(): void
    {
        $user = User::factory()->create(['password' => 'Actuel123']);
        $this->actingAs($user, 'web');

        $this->putJson('/api/v1/profile/password', [
            'current_password' => 'Faux', 'password' => 'Nouveau123', 'password_confirmation' => 'Nouveau123',
        ])->assertStatus(422);

        $this->putJson('/api/v1/profile/password', [
            'current_password' => 'Actuel123', 'password' => 'Nouveau123', 'password_confirmation' => 'Nouveau123',
        ])->assertOk();

        $this->assertTrue(Hash::check('Nouveau123', $user->fresh()->password));
    }
}
