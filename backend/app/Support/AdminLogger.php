<?php

namespace App\Support;

use App\Models\AdminLog;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;

/** Journal des actions admin (cahier des charges, section 15.6). */
final class AdminLogger
{
    public static function log(?User $admin, string $action, ?Model $subject = null, ?array $changes = null, ?Request $request = null): void
    {
        AdminLog::query()->create([
            'admin_id' => $admin?->id,
            'action' => $action,
            'subject_type' => $subject ? $subject::class : null,
            'subject_id' => $subject?->getKey(),
            'changes' => $changes,
            'ip_address' => $request?->ip(),
        ]);
    }
}
