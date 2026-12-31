<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * UC-41 / FR-31: الوارد لأدوار الإدارة الأربعة.
 * يعرض البلاغات والتقارير (الأسبوعية والشهرية) التي في مرحلة المستخدم،
 * بنوعها وحقلها وخطورتها ووقت وصولها، مع البحث والتصفية.
 * 2أ: أخصائي التقارير – الإدارة يرى البلاغات غير المستلمة وما استلمه هو فقط (FR-34).
 */
class InboxController extends Controller
{
    /** مرحلة كل دور في الإدارة (FR-33: الأخصائي ← المنسق ← المراقب ← المدير) */
    public const STAGE = [
        'HQReportsSpecialist' => 'HQReview',
        'HQCoordinator'       => 'HQConfirm',
        'Monitor'             => 'MonitorApproval',
        'DepartmentManager'   => 'ManagerApproval',
    ];

    private const TYPES = ['case', 'weekly_report', 'monthly_report'];

    // GET /hq/inbox?type=case|weekly_report|monthly_report&site=MCX&q=
    public function index(Request $request): JsonResponse
    {
        $all = $this->items($request);

        $type = $request->query('type');
        $site = $request->query('site');
        $q = mb_strtolower(trim((string) $request->query('q', '')));

        $items = $all
            ->when(in_array($type, self::TYPES, true), fn ($c) => $c->where('type', $type))
            ->when($site, fn ($c) => $c->where('site_code', $site))
            ->when($q !== '', fn ($c) => $c->filter(fn ($i) => str_contains(mb_strtolower($i['reference_no'] ?? ''), $q)
                || str_contains(mb_strtolower($i['title'] ?? ''), $q)))
            ->values();

        return response()->json([
            'stage'  => self::STAGE[$request->user()->role],
            'counts' => [
                'all'            => $all->count(),
                'case'           => $all->where('type', 'case')->count(),
                'weekly_report'  => $all->where('type', 'weekly_report')->count(),
                'monthly_report' => $all->where('type', 'monthly_report')->count(),
            ],
            'sites'  => DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']),
            'items'  => $items,
        ]);
    }

    // GET /hq/inbox/count — العدد بجانب «الوارد» في القائمة
    public function count(Request $request): JsonResponse
    {
        return response()->json(['count' => $this->items($request)->count()]);
    }

    // ---------------------------------------------------------------

    /** كل ما في مرحلة المستخدم، الأحدث وصولًا أولًا */
    private function items(Request $request): Collection
    {
        $user = $request->user();
        $stage = self::STAGE[$user->role];

        // وقت الوصول = آخر انتقال إلى مرحلة المستخدم
        $arrived = fn (string $type, string $table) => DB::table('stage_transitions')
            ->selectRaw('MAX(at)')
            ->where('subject_type', $type)
            ->where('to_stage', $stage)
            ->where(fn ($w) => $w->whereNull('from_stage')->orWhereColumn('from_stage', '!=', 'to_stage'))   // الاستلام لا يغيّر وقت الوصول
            ->whereColumn('subject_id', "{$table}.id");

        $cases = DB::table('cases')
            ->join('sites as s', 's.code', '=', 'cases.site_code')
            ->leftJoin('users as u', 'u.id', '=', 'cases.claimed_by')
            ->where('cases.stage', $stage)
            ->where('cases.is_archived', false)
            // 2أ: الأخصائي يرى غير المستلم وما استلمه هو فقط
            ->when($user->role === 'HQReportsSpecialist', fn ($w) => $w->where(fn ($x) => $x
                ->whereNull('cases.claimed_by')->orWhere('cases.claimed_by', $user->id)))
            ->select('cases.id', 'cases.reference_no', 'cases.site_code', 's.name as site', 'cases.case_type_code',
                'cases.title', 'cases.domain', 'cases.likelihood', 'cases.severity', 'cases.return_reason',
                'cases.claimed_by', 'u.name as claimed_by_name')
            ->addSelect(['arrived_at' => $arrived('case', 'cases')])
            ->get()
            ->map(function ($c) use ($user) {
                $score = $c->likelihood && $c->severity ? RiskLevel::score($c->likelihood, $c->severity) : null;

                return [
                    'type'          => 'case',
                    'id'            => $c->id,
                    'reference_no'  => $c->reference_no,
                    'site_code'     => $c->site_code,
                    'site'          => $c->site,
                    'case_type'     => $c->case_type_code,
                    'title'         => $c->title,
                    'domain'        => $c->domain,
                    'risk_score'    => $score,
                    'risk_level'    => $score ? RiskLevel::level($score) : null,
                    'arrived_at'    => $c->arrived_at,
                    'return_reason' => $c->return_reason,   // رجع من المرحلة التالية
                    'claimed'       => $c->claimed_by !== null,
                    'claimed_by_me' => (int) $c->claimed_by === (int) $user->id,
                    'claimed_by'    => $c->claimed_by_name,
                ];
            });

        $weekly = DB::table('weekly_reports')
            ->join('sites as s', 's.code', '=', 'weekly_reports.site_code')
            ->where('weekly_reports.stage', $stage)
            ->where('weekly_reports.is_archived', false)
            ->select('weekly_reports.id', 'weekly_reports.reference_no', 'weekly_reports.site_code', 's.name as site',
                'weekly_reports.period_from', 'weekly_reports.period_to', 'weekly_reports.return_reason')
            ->addSelect(['arrived_at' => $arrived('weekly_report', 'weekly_reports')])
            ->get()
            ->map(fn ($r) => [
                'type'          => 'weekly_report',
                'id'            => $r->id,
                'reference_no'  => $r->reference_no,
                'site_code'     => $r->site_code,
                'site'          => $r->site,
                'title'         => substr((string) $r->period_from, 0, 10).' → '.substr((string) $r->period_to, 0, 10),
                'period_from'   => substr((string) $r->period_from, 0, 10),
                'period_to'     => substr((string) $r->period_to, 0, 10),
                'arrived_at'    => $r->arrived_at,
                'return_reason' => $r->return_reason,
            ]);

        $monthly = DB::table('monthly_reports')
            ->join('sites as s', 's.code', '=', 'monthly_reports.site_code')
            ->where('monthly_reports.stage', $stage)
            ->where('monthly_reports.is_archived', false)
            ->select('monthly_reports.id', 'monthly_reports.reference_no', 'monthly_reports.site_code', 's.name as site',
                'monthly_reports.month', 'monthly_reports.return_reason')
            ->addSelect(['arrived_at' => $arrived('monthly_report', 'monthly_reports')])
            ->get()
            ->map(fn ($r) => [
                'type'          => 'monthly_report',
                'id'            => $r->id,
                'reference_no'  => $r->reference_no,
                'site_code'     => $r->site_code,
                'site'          => $r->site,
                'title'         => $r->month,
                'month'         => $r->month,
                'arrived_at'    => $r->arrived_at,
                'return_reason' => $r->return_reason,
            ]);

        return $cases->concat($weekly)->concat($monthly)->sortByDesc('arrived_at')->values();
    }
}