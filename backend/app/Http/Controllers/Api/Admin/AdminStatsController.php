<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Support\Facades\DB;

// لوحة تحكم مدير النظام: كل الأرقام في طلب واحد (أسرع من 4 طلبات)
// كلها من بيانات موجودة: الحسابات، والقوائم الثابتة، وسجل التدقيق
class AdminStatsController extends Controller
{
    private const SITE_ROLES = ['SiteReportsSpecialist', 'SiteHSEQCoordinator'];
    private const ROLES = [
        'SiteReportsSpecialist', 'SiteHSEQCoordinator', 'HQReportsSpecialist',
        'HQCoordinator', 'Monitor', 'DepartmentManager', 'QualityCoordinator', 'SystemAdmin',
    ];

    public function __invoke()
    {
        $users = User::get(['id', 'name', 'employee_no', 'role', 'site_code', 'is_active', 'last_login_at']);
        $active = $users->where('is_active', true);
        $sites = DB::table('sites')->where('is_active', true)->orderBy('code')->get(['code', 'name']);

        // ===== البطاقات الأربع =====
        $tiles = [
            'users'       => $users->count(),
            'active'      => $active->count(),
            'disabled'    => $users->count() - $active->count(),
            'sites'       => $sites->count(),
            'departments' => DB::table('departments')->where('is_active', true)->count(),
        ];

        // ===== نشاط النظام آخر 7 أيام (من سجل التدقيق) =====
        $from = now()->subDays(6)->startOfDay();
        $perDay = DB::table('audit_logs')
            ->where('at', '>=', $from)
            ->selectRaw('DATE(at) as day, SUM(is_automatic = 0) as manual, SUM(is_automatic = 1) as auto')
            ->groupBy('day')
            ->get()
            ->keyBy('day');
        $activity = collect(range(6, 0))->map(function ($i) use ($perDay) {
            $day = now()->subDays($i)->toDateString();
            return [
                'day'    => $day,
                'manual' => (int) ($perDay[$day]->manual ?? 0),
                'auto'   => (int) ($perDay[$day]->auto ?? 0),
            ];
        })->values();

        // ===== الحسابات المفعّلة حسب الدور =====
        $byRole = collect(self::ROLES)->map(fn ($r) => [
            'role'  => $r,
            'count' => $active->where('role', $r)->count(),
        ])->values();

        // ===== جاهزية كل حقل: هل فيه أخصائي تقارير ومنسق HSEQ مفعّلين؟ =====
        $bySite = $sites->map(fn ($s) => [
            'code'         => $s->code,
            'name'         => $s->name,
            'reporters'    => $active->where('site_code', $s->code)->where('role', 'SiteReportsSpecialist')->count(),
            'coordinators' => $active->where('site_code', $s->code)->where('role', 'SiteHSEQCoordinator')->count(),
        ])->values();

        // ===== يحتاج انتباهك =====
        $alerts = [];

        // 1) حقل ناقصه أخصائي تقارير أو منسق HSEQ مفعّل: بلاغاته ما تقدرش تمشي في المسار
        foreach ($sites as $s) {
            foreach (self::SITE_ROLES as $r) {
                if (! $active->where('site_code', $s->code)->where('role', $r)->count()) {
                    $alerts[] = ['type' => 'site_missing', 'site' => $s->code, 'role' => $r];
                }
            }
        }

        // 2) دور في الإدارة ما فيهش ولا حساب مفعّل
        foreach (array_diff(self::ROLES, self::SITE_ROLES) as $r) {
            if (! $active->where('role', $r)->count()) {
                $alerts[] = ['type' => 'role_missing', 'role' => $r];
            }
        }

        // 3) FR-121: مدير نظام ما دخلش 30 يومًا
        foreach ($active->where('role', 'SystemAdmin') as $u) {
            if (! $u->last_login_at || $u->last_login_at->lt(now()->subDays(30))) {
                $alerts[] = ['type' => 'idle_admin', 'name' => $u->name,
                             'days' => $u->last_login_at ? (int) $u->last_login_at->diffInDays(now()) : null];
            }
        }

        // 4) حسابات مفعّلة ما دخلتش أبدًا (ممكن الإيميل ما وصلهمش)
        $never = $active->whereNull('last_login_at');
        if ($never->count()) {
            $alerts[] = ['type' => 'never_logged', 'count' => $never->count(),
                         'names' => $never->take(3)->pluck('name')->values()];
        }

        return response()->json(compact('tiles', 'activity', 'byRole', 'bySite', 'alerts'));
    }
}