<?php

namespace Tests\Feature\Admin;

use App\Models\User;
use Database\Seeders\UserSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

/** Le mot de passe admin par défaut est écrit dans le dépôt public : il ne doit jamais servir en ligne. */
class DefaultAdminTest extends TestCase
{
    use RefreshDatabase;

    private array $envSauvegarde = [];

    protected function tearDown(): void
    {
        foreach ($this->envSauvegarde as $cle => $valeur) {
            $this->definirEnv($cle, $valeur);
        }
        parent::tearDown();
    }

    private function definirEnv(string $cle, ?string $valeur): void
    {
        if (! array_key_exists($cle, $this->envSauvegarde)) {
            $this->envSauvegarde[$cle] = $_ENV[$cle] ?? null;
        }

        if ($valeur === null) {
            unset($_ENV[$cle], $_SERVER[$cle]);
            putenv($cle);
        } else {
            $_ENV[$cle] = $_SERVER[$cle] = $valeur;
            putenv("{$cle}={$valeur}");
        }
    }

    private function adminParDefaut(): User
    {
        return User::factory()->admin()->create(['password' => UserSeeder::DEFAULT_ADMIN_PASSWORD]);
    }

    public function test_le_mot_de_passe_par_defaut_est_remplace_par_admin_password(): void
    {
        $this->definirEnv('ADMIN_PASSWORD', 'Un-Vrai-Secret-2026');
        $admin = $this->adminParDefaut();

        $this->artisan('admin:secure-default')->assertSuccessful();

        $admin->refresh();
        $this->assertFalse(Hash::check(UserSeeder::DEFAULT_ADMIN_PASSWORD, $admin->password));
        $this->assertTrue(Hash::check('Un-Vrai-Secret-2026', $admin->password));
        $this->assertFalse((bool) $admin->is_blocked);
    }

    public function test_sans_admin_password_le_compte_par_defaut_est_bloque(): void
    {
        $this->definirEnv('ADMIN_PASSWORD', null);
        $admin = $this->adminParDefaut();

        $this->artisan('admin:secure-default')->assertSuccessful();

        $this->assertTrue((bool) $admin->fresh()->is_blocked);
    }

    public function test_un_admin_avec_son_propre_mot_de_passe_n_est_pas_touche(): void
    {
        $this->definirEnv('ADMIN_PASSWORD', null);
        $admin = User::factory()->admin()->create(['password' => 'Mon-Mot-De-Passe-Perso']);

        $this->artisan('admin:secure-default')->assertSuccessful();

        $admin->refresh();
        $this->assertFalse((bool) $admin->is_blocked);
        $this->assertTrue(Hash::check('Mon-Mot-De-Passe-Perso', $admin->password));
    }

    public function test_en_production_pas_d_admin_sans_identifiants(): void
    {
        $this->app['env'] = 'production';
        $this->definirEnv('ADMIN_EMAIL', null);
        $this->definirEnv('ADMIN_PASSWORD', null);

        $this->seed(UserSeeder::class);

        $this->assertDatabaseMissing('users', ['email' => UserSeeder::DEFAULT_ADMIN_EMAIL]);
        $this->assertDatabaseMissing('users', ['role' => 'admin']);
    }

    public function test_en_local_l_admin_de_demo_est_cree(): void
    {
        $this->definirEnv('ADMIN_EMAIL', null);
        $this->definirEnv('ADMIN_PASSWORD', null);

        $this->seed(UserSeeder::class);

        $this->assertDatabaseHas('users', ['email' => UserSeeder::DEFAULT_ADMIN_EMAIL, 'role' => 'admin']);
    }
}
