<?php

namespace App\Console\Commands;

use App\Enums\UserRole;
use App\Models\User;
use App\Support\AdminLogger;
use Database\Seeders\UserSeeder;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * Lancée à chaque démarrage en ligne : un admin qui a encore le mot de passe
 * par défaut (écrit dans le dépôt public) reçoit ADMIN_PASSWORD s'il est
 * défini, sinon son compte est bloqué.
 */
class SecureDefaultAdmin extends Command
{
    protected $signature = 'admin:secure-default';

    protected $description = 'Neutralise les comptes admin qui utilisent encore le mot de passe par défaut';

    public function handle(): int
    {
        $newPassword = (string) env('ADMIN_PASSWORD', '');
        $canReset = $newPassword !== '' && $newPassword !== UserSeeder::DEFAULT_ADMIN_PASSWORD;
        $fixed = 0;

        User::query()->where('role', UserRole::Admin)->each(function (User $admin) use ($canReset, $newPassword, &$fixed) {
            if (! Hash::check(UserSeeder::DEFAULT_ADMIN_PASSWORD, $admin->password)) {
                return;
            }

            if ($canReset) {
                $admin->forceFill(['password' => $newPassword])->save();
                $action = 'admin.default_password_replaced';
            } else {
                $admin->forceFill(['is_blocked' => true])->save();
                $action = 'admin.default_password_blocked';
            }

            // Déconnecte quiconque serait entré avec l'ancien mot de passe
            $admin->forceFill(['remember_token' => Str::random(60)])->save();
            $admin->tokens()->delete();
            if (config('session.driver') === 'database') {
                DB::table(config('session.table', 'sessions'))->where('user_id', $admin->id)->delete();
            }
            AdminLogger::log(null, $action, $admin);
            $this->warn("Compte admin #{$admin->id} : mot de passe par défaut neutralisé ({$action}).");
            $fixed++;
        });

        $this->info($fixed === 0 ? 'Aucun admin avec le mot de passe par défaut.' : "{$fixed} compte(s) admin sécurisé(s).");

        return self::SUCCESS;
    }
}
