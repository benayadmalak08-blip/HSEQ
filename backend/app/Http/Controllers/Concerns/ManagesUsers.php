<?php

namespace App\Http\Controllers\Concerns;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Mail;

trait ManagesUsers
{
    protected array $siteRoles = ['SiteReportsSpecialist', 'SiteHSEQCoordinator'];
    protected array $roles = [
        'SiteReportsSpecialist', 'SiteHSEQCoordinator', 'HQReportsSpecialist',
        'HQCoordinator', 'Monitor', 'DepartmentManager', 'QualityCoordinator', 'SystemAdmin',
    ];

    protected function isLastActiveOfRole(User $user): bool
    {
        return User::where('role', $user->role)
            ->where('is_active', true)
            ->when(in_array($user->role, $this->siteRoles), fn ($q) => $q->where('site_code', $user->site_code))
            ->count() <= 1;
    }

    protected function userRow(User $u): array
    {
        return [
            'id' => $u->id, 'employee_no' => $u->employee_no, 'name' => $u->name,
            'first_name_en' => $u->first_name_en, 'email' => $u->email,
            'role' => $u->role, 'site_code' => $u->site_code,
            'is_active' => $u->is_active, 'last_login_at' => $u->last_login_at,
        ];
    }

    // يرجّع true لو انبعت الإيميل، وfalse لو فشل (والسبب يتسجل في laravel.log)
    protected function sendMail(string $to, $mailable): bool
    {
        try {
            Mail::to($to)->send($mailable);
            return true;
        } catch (\Throwable $e) {
            \Log::warning('فشل إرسال البريد: ' . $e->getMessage());
            return false;
        }
    }

    protected function logAction(int $userId, string $description): void
    {
        DB::table('audit_logs')->insert([
            'user_id' => $userId, 'description' => $description,
            'is_automatic' => false, 'at' => now(),
        ]);
    }
}