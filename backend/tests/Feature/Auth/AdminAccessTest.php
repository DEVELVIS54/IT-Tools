<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminAccessTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        config(['sanctum.stateful' => ['localhost:4200']]);
        $this->withHeaders(['Origin' => 'http://localhost:4200', 'Accept' => 'application/json']);
    }

    public function test_un_visiteur_ne_peut_pas_acceder_a_l_admin(): void
    {
        $this->getJson('/api/v1/admin/ping')->assertUnauthorized();
    }

    public function test_un_client_ne_peut_pas_acceder_a_l_admin(): void
    {
        $client = User::factory()->create();

        $this->actingAs($client, 'web')->getJson('/api/v1/admin/ping')
            ->assertForbidden()
            ->assertJsonPath('message', 'Accès réservé aux administrateurs.');
    }

    public function test_un_admin_accede_a_l_admin(): void
    {
        $admin = User::factory()->admin()->create();

        $this->actingAs($admin, 'web')->getJson('/api/v1/admin/ping')->assertOk();
    }

    public function test_un_compte_bloque_est_deconnecte(): void
    {
        $user = User::factory()->blocked()->create();

        $this->actingAs($user, 'web')->getJson('/api/v1/auth/me')
            ->assertForbidden()
            ->assertJsonPath('message', __('auth.blocked'));
    }
}
