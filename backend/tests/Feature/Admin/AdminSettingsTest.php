<?php

namespace Tests\Feature\Admin;

use App\Models\Setting;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/** Numéros de la boutique (boutons Appeler / WhatsApp) modifiables par l'admin. */
class AdminSettingsTest extends TestCase
{
    use RefreshDatabase;

    public function test_l_admin_enregistre_les_numeros_et_le_site_les_affiche(): void
    {
        $admin = User::factory()->admin()->create();

        $this->actingAs($admin, 'web')->putJson('/api/v1/admin/settings', [
            'contact_phone' => '+226 54 79 14 68',
            'contact_whatsapp' => '+226 54 79 14 68',
            'contact_email' => 'contact@example.com',
        ])->assertOk()->assertJsonPath('data.contact_phone', '+226 54 79 14 68');

        $this->getJson('/api/v1/settings')
            ->assertOk()
            ->assertJsonPath('data.contact_phone', '+226 54 79 14 68')
            ->assertJsonPath('data.contact_whatsapp', '+226 54 79 14 68');
    }

    public function test_numero_invalide_refuse(): void
    {
        $admin = User::factory()->admin()->create();

        $this->actingAs($admin, 'web')->putJson('/api/v1/admin/settings', ['contact_phone' => 'abc'])
            ->assertUnprocessable();
    }

    public function test_un_client_ne_peut_pas_modifier_les_parametres(): void
    {
        $client = User::factory()->create();

        $this->actingAs($client, 'web')->putJson('/api/v1/admin/settings', ['contact_phone' => '+226 00 00 00 01'])
            ->assertForbidden();
        $this->assertNotSame('+226 00 00 00 01', Setting::get('contact.phone'));
    }

    public function test_la_migration_remplace_les_numeros_provisoires_seulement(): void
    {
        Setting::put('contact', 'contact.phone', '+226 00 00 00 00');
        Setting::put('contact', 'contact.whatsapp', '+226 71 11 11 11'); // déjà modifié par l'admin

        $migration = require database_path('migrations/2026_12_17_000001_coordonnees_reelles_boutique.php');
        $migration->up();

        $this->assertSame('+226 54 79 14 68', Setting::get('contact.phone'));
        $this->assertSame('+226 71 11 11 11', Setting::get('contact.whatsapp'));
    }
}
