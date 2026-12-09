<?php

namespace App\Http\Controllers\Concerns;

use Illuminate\Support\Facades\DB;

trait WritesAuditLog
{
    protected function logAction(int $userId, string $description): void
    {
        DB::table('audit_logs')->insert([
            'user_id'      => $userId,
            'description'  => $description,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }
}