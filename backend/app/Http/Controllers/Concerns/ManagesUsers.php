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

    /**
     * FR-118: آخر حساب مفعّل بدوره في الإدارة ما يتعطّلش وما يتبدّلش دوره.
     * أدوار الحقل مستثناة: لكل حقل أخصائي واحد ومنسق واحد فقط، فلازم يقدر مدير النظام
     * يعطّل الحالي قبل ما يضيف البديل. البلاغات مربوطة بالحقل، فتوصل للبديل تلقائيًا.
     */
    protected function isLastActiveOfRole(User $user): bool
    {
        if (in_array($user->role, $this->siteRoles, true)) {
            return false;
        }

        return User::where('role', $user->role)
            ->where('is_active', true)
            ->count() <= 1;
    }

    /**
     * قاعدة عمل: أخصائي تقارير واحد ومنسق HSEQ واحد مفعّلان لكل حقل (منع، بدون متابعة).
     * يرجّع ردّ رفض (409) إذا وُجد حساب مفعّل آخر بنفس الدور في نفس الحقل.
     */
    protected function siteSlotTaken(string $role, ?string $siteCode, ?int $exceptId = null)
    {
        if (! $siteCode || ! in_array($role, $this->siteRoles, true)) {
            return null;
        }
        $other = User::where('role', $role)
            ->where('site_code', $siteCode)
            ->where('is_active', true)
            ->when($exceptId, fn ($q) => $q->where('id', '!=', $exceptId))
            ->first(['name', 'employee_no']);
        if (! $other) {
            return null;
        }
        $roleAr = $role === 'SiteHSEQCoordinator' ? 'منسق HSEQ – الحقل' : 'أخصائي التقارير – الحقل';

        return response()->json([
            'code'    => 'site_slot_taken',
            'message' => "لا يمكن حفظ الحساب: يوجد حساب مفعّل بدور «{$roleAr}» في هذا الحقل ({$other->name} – {$other->employee_no}). يُرجى تعطيل الحساب الحالي أولًا.",
        ], 409);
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