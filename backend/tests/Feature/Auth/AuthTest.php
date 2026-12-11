<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use App\Notifications\ResetPasswordNotification;
use App\Notifications\VerifyEmailNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\URL;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'sanctum.stateful' => ['localhost:4200'],
            'ittools.frontend_url' => 'http://localhost:4200',
        ]);

        // Simule le front Angular (requêtes "stateful" avec session)
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    public function test_inscription_cree_le_compte_et_envoie_l_email_de_verification(): void
    {
        Notification::fake();

        $response = $this->postJson('/api/v1/auth/register', [
            'first_name' => 'Awa',
            'last_name' => 'Kaboré',
            'email' => 'AWA@Example.com',
            'phone' => '+226 70 00 00 00',
            'password' => 'MotDePasse1',
            'password_confirmation' => 'MotDePasse1',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.email', 'awa@example.com')
            ->assertJsonPath('data.role', 'client')
            ->assertJsonPath('data.email_verified', false)
            ->assertJsonPath('errors', null);

        $user = User::query()->where('email', 'awa@example.com')->firstOrFail();
        $this->assertAuthenticatedAs($user, 'web');
        $this->assertTrue(Hash::check('MotDePasse1', $user->password));
        Notification::assertSentTo($user, VerifyEmailNotification::class);
    }

    public function test_inscription_refuse_un_email_deja_utilise_et_un_mot_de_passe_faible(): void
    {
        User::factory()->create(['email' => 'deja@example.com']);

        $this->postJson('/api/v1/auth/register', [
            'first_name' => 'X',
            'last_name' => 'Y',
            'email' => 'deja@example.com',
            'password' => 'court',
            'password_confirmation' => 'court',
        ])->assertStatus(422)->assertJsonValidationErrors(['email', 'password']);
    }

    public function test_inscription_ne_permet_pas_de_devenir_admin(): void
    {
        $this->postJson('/api/v1/auth/register', [
            'first_name' => 'Pirate',
            'last_name' => 'Test',
            'email' => 'pirate@example.com',
            'password' => 'MotDePasse1',
            'password_confirmation' => 'MotDePasse1',
            'role' => 'admin',
            'is_blocked' => false,
        ])->assertCreated()->assertJsonPath('data.role', 'client');
    }

    public function test_connexion_avec_bons_identifiants(): void
    {
        $user = User::factory()->create(['password' => 'MotDePasse1']);

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'MotDePasse1'])
            ->assertOk()
            ->assertJsonPath('data.id', $user->id)
            ->assertJsonPath('message', 'Connexion réussie.');

        $this->assertAuthenticatedAs($user, 'web');
    }

    public function test_connexion_refusee_avec_mauvais_mot_de_passe(): void
    {
        $user = User::factory()->create(['password' => 'MotDePasse1']);

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'Mauvais1'])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['email']);

        $this->assertGuest('web');
    }

    public function test_un_compte_bloque_ne_peut_pas_se_connecter(): void
    {
        $user = User::factory()->blocked()->create(['password' => 'MotDePasse1']);

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'MotDePasse1'])
            ->assertStatus(422)
            ->assertJsonPath('errors.email.0', __('auth.blocked'));

        $this->assertGuest('web');
    }

    public function test_connexion_bloquee_apres_5_echecs(): void
    {
        $user = User::factory()->create(['password' => 'MotDePasse1']);

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'Mauvais1'])->assertStatus(422);
        }

        $this->postJson('/api/v1/auth/login', ['email' => $user->email, 'password' => 'MotDePasse1'])
            ->assertStatus(429);
    }

    public function test_me_renvoie_401_pour_un_visiteur(): void
    {
        $this->getJson('/api/v1/auth/me')
            ->assertUnauthorized()
            ->assertExactJson(['data' => null, 'message' => 'Vous devez être connecté.', 'errors' => null]);
    }

    public function test_me_renvoie_l_utilisateur_connecte(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'web')->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', $user->email)
            ->assertJsonPath('data.is_admin', false);
    }

    public function test_deconnexion(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'web')->postJson('/api/v1/auth/logout')->assertOk();

        $this->assertGuest('web');
    }

    public function test_lien_de_verification_confirme_l_adresse(): void
    {
        $user = User::factory()->unverified()->create();

        $url = URL::temporarySignedRoute('verification.verify', now()->addMinutes(60), [
            'id' => $user->id,
            'hash' => sha1($user->email),
        ]);

        $this->get($url)->assertRedirect('http://localhost:4200/connexion?verifie=1');

        $this->assertTrue($user->fresh()->hasVerifiedEmail());
    }

    public function test_lien_de_verification_falsifie_refuse(): void
    {
        $user = User::factory()->unverified()->create();

        $this->getJson("/api/v1/auth/email/verify/{$user->id}/".sha1($user->email).'?signature=faux')
            ->assertForbidden()
            ->assertJsonPath('message', 'Ce lien est invalide ou a expiré.');

        $this->assertFalse($user->fresh()->hasVerifiedEmail());
    }

    public function test_mot_de_passe_oublie_envoie_le_lien_sans_reveler_les_comptes(): void
    {
        Notification::fake();
        $user = User::factory()->create();

        $this->postJson('/api/v1/auth/forgot-password', ['email' => $user->email])->assertOk();
        Notification::assertSentTo($user, ResetPasswordNotification::class);

        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'inconnu@example.com'])
            ->assertOk()
            ->assertJsonPath('message', __('passwords.sent_generic'));
    }

    public function test_reinitialisation_du_mot_de_passe(): void
    {
        $user = User::factory()->create();
        $token = Password::broker()->createToken($user);

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => $token,
            'email' => $user->email,
            'password' => 'NouveauMdp9',
            'password_confirmation' => 'NouveauMdp9',
        ])->assertOk();

        $this->assertTrue(Hash::check('NouveauMdp9', $user->fresh()->password));
    }

    public function test_reinitialisation_refusee_avec_un_jeton_invalide(): void
    {
        $user = User::factory()->create();

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => 'jeton-invalide',
            'email' => $user->email,
            'password' => 'NouveauMdp9',
            'password_confirmation' => 'NouveauMdp9',
        ])->assertStatus(422);
    }
}
