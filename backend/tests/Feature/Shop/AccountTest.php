<?php

namespace Tests\Feature\Shop;

use App\Models\User;
use Illuminate\Support\Facades\Notification;
use App\Notifications\VerifyEmailNotification;
use App\Notifications\EmailChangedNotification;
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

    public function test_changer_d_email_exige_le_mot_de_passe_actuel(): void
    {
        Notification::fake();
        $user = User::factory()->create(['email' => 'ancien@example.com', 'password' => 'Actuel123']);
        $this->actingAs($user, 'web');
        $profil = ['first_name' => 'Awa', 'last_name' => 'O', 'email' => 'nouveau@example.com'];

        $this->putJson('/api/v1/profile', $profil)->assertJsonValidationErrors('current_password');
        $this->putJson('/api/v1/profile', $profil + ['current_password' => 'Faux'])
            ->assertJsonValidationErrors('current_password');
        $this->assertSame('ancien@example.com', $user->fresh()->email);
        Notification::assertNothingSent();

        $this->putJson('/api/v1/profile', $profil + ['current_password' => 'Actuel123'])->assertOk();

        $user = $user->fresh();
        $this->assertSame('nouveau@example.com', $user->email);
        $this->assertNull($user->email_verified_at);
        Notification::assertSentTo($user, VerifyEmailNotification::class);
        Notification::assertSentOnDemand(EmailChangedNotification::class,
            fn ($n, $canaux, $dest) => $dest->routes['mail'] === 'ancien@example.com'
                && ! str_contains(implode(' ', $n->toMail($dest)->introLines), 'nouveau@example.com'));
    }

    public function test_en_tetes_de_securite_presents(): void
    {
        $this->getJson('/api/v1/categories')
            ->assertHeader('X-Frame-Options', 'DENY')
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertHeaderMissing('Strict-Transport-Security');

        $this->getJson('https://localhost/api/v1/categories')->assertHeader('Strict-Transport-Security');
    }
}
