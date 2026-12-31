<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use App\Support\WeeklyFigures as WF;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * FR-92: إحصائيات الفترة لأدوار الإدارة.
 * GET /hq/stats?from=&to=&site=
 *
 * - البلاغات اللي وصلت الإدارة (AT_HQ)، حسب تاريخ الحدث، والمؤرشف منها داخل في الحساب.
 * - حسب الحقل والمجال والنوع والخطورة، وأكثر القواعد الذهبية مخالفة، وأكثر الأسباب المباشرة.
 * - الإجراءات لكل مجال: الصادرة والمغلقة والمعلّقة، ونسبة المغلق في موعده.
 * - عدد حالات عدم المطابقة في الفترة (حسب تاريخها).
 * - الأيام منذ آخر LTI: من كل البلاغات مش بس الفترة.
 */
class StatsController extends Controller
{
    private const TOP = 8;

    public function __invoke(Request $request): JsonResponse
    {
        $date = fn (string $k) => preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) $request->query($k)) ? $request->query($k) : null;
        $from = $date('from');
        $to = $date('to');
        $site = $request->query('site') ?: null;

        // البلاغات اللي وصلت الإدارة + تصفية الحقل
        $base = fn () => DB::table('cases as c')
            ->whereIn('c.stage', WF::AT_HQ)
            ->when($site, fn ($w) => $w->where('c.site_code', $site));
        // + تصفية الفترة (تاريخ الحدث)
        $inPeriod = fn () => $base()
            ->when($from, fn ($w) => $w->whereDate('c.event_date', '>=', $from))
            ->when($to, fn ($w) => $w->whereDate('c.event_date', '<=', $to));

        $cases = $inPeriod()
            ->leftJoin('sites as s', 's.code', '=', 'c.site_code')
            ->get(['c.id', 'c.site_code', 's.name as site', 'c.domain', 'c.case_type_code as type', 'c.likelihood', 'c.severity']);

        $count = fn ($list, string $field) => $list->groupBy(fn ($c) => $c->{$field} ?? 'none')->map->count();

        $bySite = $cases->groupBy('site_code')
            ->map(fn ($g, $code) => ['key' => $code, 'label' => $g->first()->site ?? $code, 'n' => $g->count()])
            ->sortByDesc('n')->values();

        $risk = $cases->map(fn ($c) => $c->likelihood && $c->severity
            ? RiskLevel::level(RiskLevel::score((int) $c->likelihood, (int) $c->severity)) : 'none');

        $ids = $cases->pluck('id');

        // أكثر القواعد الذهبية مخالفة
        $rules = DB::table('cases as c')->join('golden_rules as g', 'g.id', '=', 'c.golden_rule_id')
            ->whereIn('c.id', $ids)
            ->groupBy('g.id', 'g.name')->orderByDesc('n')->limit(self::TOP)
            ->get(['g.name as label', DB::raw('count(*) as n')]);

        // أكثر الأسباب المباشرة تكرارًا (من تفاصيل الحوادث)
        $causes = DB::table('incident_details as i')
            ->whereIn('i.case_id', $ids)->whereNotNull('i.immediate_cause')->where('i.immediate_cause', '!=', '')
            ->groupBy('i.immediate_cause')->orderByDesc('n')->limit(self::TOP)
            ->get(['i.immediate_cause as label', DB::raw('count(*) as n')]);

        // الإجراءات لكل مجال
        $actions = DB::table('case_actions as a')->join('cases as c', 'c.id', '=', 'a.case_id')
            ->whereIn('a.case_id', $ids)
            ->get(['c.domain', 'a.closure_stage', 'a.due_date', 'a.closed_at']);
        $today = Carbon::today()->toDateString();
        $byDomain = [];
        foreach (['Safety', 'Health', 'Environment', 'none'] as $d) {
            $list = $actions->filter(fn ($a) => ($a->domain ?? 'none') === $d);
            if ($d === 'none' && $list->isEmpty()) {
                continue;
            }
            $closed = $list->where('closure_stage', 'Closed');
            $open = $list->where('closure_stage', '!=', 'Closed');
            $byDomain[] = [
                'key'     => $d,
                'issued'  => $list->count(),
                'closed'  => $closed->count(),
                'pending' => $open->count(),
                'late'    => $open->filter(fn ($a) => substr((string) $a->due_date, 0, 10) < $today)->count(),
            ];
        }
        $closedAll = $actions->where('closure_stage', 'Closed');
        $onTime = $closedAll->filter(fn ($a) => $a->closed_at && substr((string) $a->closed_at, 0, 10) <= substr((string) $a->due_date, 0, 10))->count();

        // حالات عدم المطابقة في الفترة
        $nc = DB::table('nonconformities as n')->join('audits as au', 'au.id', '=', 'n.audit_id')
            ->when($site, fn ($w) => $w->where('au.site_code', $site))
            ->when($from, fn ($w) => $w->whereDate('n.nc_date', '>=', $from))
            ->when($to, fn ($w) => $w->whereDate('n.nc_date', '<=', $to))
            ->count();

        // آخر إصابة مضيّعة للوقت (LTI): من كل البلاغات
        $lastLti = $base()->join('incident_details as i', 'i.case_id', '=', 'c.id')
            ->where('c.case_type_code', 'INC')->where('i.harm_type', 'Injury')->where('i.grade_or_class', 'LTI')
            ->max('c.event_date');

        return response()->json([
            'total'     => $cases->count(),
            'by_site'   => $bySite,
            'by_domain' => $count($cases, 'domain'),
            'by_type'   => $count($cases, 'type'),
            'by_risk'   => $risk->countBy(),
            'rules'     => $rules,
            'causes'    => $causes,
            'actions'   => $byDomain,
            'on_time'   => ['closed' => $closedAll->count(), 'on_time' => $onTime,
                'pct' => $closedAll->count() ? round($onTime * 100 / $closedAll->count()) : null],
            'nc_count'  => $nc,
            'lti'       => ['last' => $lastLti ? substr((string) $lastLti, 0, 10) : null,
                'days' => $lastLti ? (int) Carbon::parse($lastLti)->startOfDay()->diffInDays(Carbon::today()) : null],
            'sites'     => DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']),
        ]);
    }
}