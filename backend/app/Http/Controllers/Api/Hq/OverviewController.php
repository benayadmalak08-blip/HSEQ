<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use App\Support\WeeklyFigures as WF;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * UC-54 / FR-93: النظرة العامة لمستخدمي الإدارة (لوحة التحكم).
 * المؤشرات: بلاغات الفترة، والمفتوحة، والحوادث، والإجراءات المتأخرة،
 * والحقول التي لم ترسل التقرير الأسبوعي، والبلاغات عالية الخطورة المفتوحة،
 * وتوزيع بلاغات الفترة حسب الحقل. واختيار أي رقم يعرض عناصره (المسار 2أ).
 *
 * ⚠️ قرار: البلاغ يُحسب للإدارة بعد أن يصلها (تجاوز مراجعة منسق الحقل، WF::AT_HQ)،
 * مثل التقرير الأسبوعي (FR-48). المسودات وبانتظار منسق الحقل لا تُحسب.
 */
class OverviewController extends Controller
{
    private const PERIODS = ['week', 'month', 'year'];

    private const OPEN_ACTION = ['NotSubmitted', 'ReturnedToSpecialist'];

    // GET /hq/overview?period=week|month|year
    public function index(Request $request): JsonResponse
    {
        [$period, $from, $to] = $this->period($request);
        $week = $this->lastWeek();

        $byType = $this->periodCases($from, $to)
            ->select('c.case_type_code', DB::raw('COUNT(*) as n'))
            ->groupBy('c.case_type_code')
            ->pluck('n', 'case_type_code');

        $bySite = DB::table('sites as s')
            ->where('s.is_active', true)
            ->leftJoinSub(
                $this->periodCases($from, $to)->select('c.site_code', DB::raw('COUNT(*) as n'))->groupBy('c.site_code'),
                'x', 'x.site_code', '=', 's.code'
            )
            ->orderByDesc(DB::raw('COALESCE(x.n, 0)'))
            ->orderBy('s.name')
            ->get(['s.code', 's.name', DB::raw('COALESCE(x.n, 0) as count')])
            ->map(fn ($r) => ['code' => $r->code, 'name' => $r->name, 'count' => (int) $r->count]);

        return response()->json([
            'period' => $period,
            'from'   => $from,
            'to'     => $to,
            'week'   => $week,   // الأسبوع المنتهي الذي يُفحص إرسال تقريره
            'kpis'   => [
                'cases'          => (int) $byType->sum(),
                'open'           => $this->openCases()->count(),
                'incidents'      => (int) ($byType['INC'] ?? 0),
                'late_actions'   => $this->lateActions()->count(),
                'weekly_missing' => count($this->weeklyMissing($week['from'])),
                'high_open'      => $this->highOpen()->count(),
            ],
            'by_type' => collect(['UA', 'UC', 'NM', 'INC'])->mapWithKeys(fn ($t) => [$t => (int) ($byType[$t] ?? 0)]),
            'by_site' => $bySite,
        ]);
    }

    // GET /hq/overview/items?kpi=cases|open|incidents|late_actions|weekly_missing|high_open&period=
    // المسار 2أ: العناصر التي يمثلها الرقم
    public function items(Request $request): JsonResponse
    {
        [, $from, $to] = $this->period($request);
        $kpi = (string) $request->query('kpi');

        if ($kpi === 'late_actions') {
            $today = now()->toDateString();
            $rows = $this->lateActions()
                ->join('departments as d', 'd.id', '=', 'a.department_id')
                ->join('sites as s', 's.code', '=', 'c.site_code')
                ->orderBy('a.due_date')
                ->limit(200)
                ->get(['a.id', 'a.case_id', 'c.reference_no', 'c.site_code', 's.name as site',
                    'a.type', 'a.description', 'd.name as department', 'a.due_date'])
                ->map(function ($a) use ($today) {
                    $due = substr((string) $a->due_date, 0, 10);

                    return [
                        'id'           => $a->id,
                        'case_id'      => $a->case_id,
                        'reference_no' => $a->reference_no,
                        'site_code'    => $a->site_code,
                        'site'         => $a->site,
                        'type'         => $a->type,
                        'description'  => $a->description,
                        'department'   => $a->department,
                        'due_date'     => $due,
                        'days_late'    => (int) CarbonImmutable::parse($due)->diffInDays(CarbonImmutable::parse($today)),
                    ];
                });

            return response()->json(['kind' => 'actions', 'items' => $rows]);
        }

        if ($kpi === 'weekly_missing') {
            $week = $this->lastWeek();

            return response()->json(['kind' => 'sites', 'week' => $week, 'items' => $this->weeklyMissing($week['from'])]);
        }

        $q = match ($kpi) {
            'cases'     => $this->periodCases($from, $to),
            'incidents' => $this->periodCases($from, $to)->where('c.case_type_code', 'INC'),
            'open'      => $this->openCases(),
            'high_open' => $this->highOpen(),
            default     => abort(422, __('hseq.invalid_kpi')),
        };

        $rows = $q->join('sites as s', 's.code', '=', 'c.site_code')
            ->orderByDesc('c.event_date')
            ->orderByDesc('c.id')
            ->limit(200)
            ->get(['c.id', 'c.reference_no', 'c.site_code', 's.name as site', 'c.case_type_code',
                'c.title', 'c.domain', 'c.event_date', 'c.stage', 'c.likelihood', 'c.severity'])
            ->map(function ($c) {
                $score = $c->likelihood && $c->severity ? RiskLevel::score($c->likelihood, $c->severity) : null;

                return [
                    'id'           => $c->id,
                    'reference_no' => $c->reference_no,
                    'site_code'    => $c->site_code,
                    'site'         => $c->site,
                    'type'         => $c->case_type_code,
                    'title'        => $c->title,
                    'domain'       => $c->domain,
                    'event_date'   => $c->event_date ? substr((string) $c->event_date, 0, 10) : null,
                    'stage'        => $c->stage,
                    'risk_score'   => $score,
                    'risk_level'   => $score ? RiskLevel::level($score) : null,
                ];
            });

        return response()->json(['kind' => 'cases', 'items' => $rows]);
    }

    // ---------------------------------------------------------------

    /** الفترة: الأسبوع الحالي (من الأحد) أو الشهر أو السنة، حتى اليوم */
    private function period(Request $request): array
    {
        $p = (string) $request->query('period', 'month');
        if (! in_array($p, self::PERIODS, true)) {
            $p = 'month';
        }
        $today = CarbonImmutable::now(WF::TZ)->startOfDay();
        $from = match ($p) {
            'week'  => WF::weekStart($today),
            'year'  => $today->startOfYear(),
            default => $today->startOfMonth(),
        };

        return [$p, $from->toDateString(), $today->toDateString()];
    }

    /** آخر أسبوع انتهى (الأحد–السبت) */
    private function lastWeek(): array
    {
        $from = WF::weekStart(CarbonImmutable::now(WF::TZ))->subDays(7);

        return [
            'from' => $from->toDateString(),
            'to'   => $from->addDays(6)->toDateString(),
            'due'  => WF::dueDate($from)->toDateString(),
        ];
    }

    /** بلاغات وصلت الإدارة (غير مؤرشفة) */
    private function hqCases()
    {
        return DB::table('cases as c')
            ->whereIn('c.stage', WF::AT_HQ)
            ->where('c.is_archived', false);
    }

    /** بلاغات الفترة حسب تاريخ الحدث */
    private function periodCases(string $from, string $to)
    {
        return $this->hqCases()->whereBetween('c.event_date', [$from, $to]);
    }

    /** المفتوحة: وصلت الإدارة ولم تُغلق */
    private function openCases()
    {
        return $this->hqCases()->where('c.stage', '!=', 'Closed');
    }

    /** عالية الخطورة المفتوحة (الدرجة 12–25) */
    private function highOpen()
    {
        return $this->openCases()->whereRaw('c.likelihood * c.severity >= 12');
    }

    /** الإجراءات المتأخرة: بلاغها معتمد، ولم تُنفَّذ، وموعدها فات (نفس تعريف تطبيق الحقل) */
    private function lateActions()
    {
        return DB::table('case_actions as a')
            ->join('cases as c', 'c.id', '=', 'a.case_id')
            ->where('c.stage', 'InExecution')
            ->where('c.is_archived', false)
            ->whereIn('a.closure_stage', self::OPEN_ACTION)
            ->where('a.due_date', '<', now()->toDateString());
    }

    /** الحقول المفعّلة التي لم ترسل تقرير الأسبوع (لا يوجد، أو مسودة، أو مُرجَع) */
    private function weeklyMissing(string $weekFrom): array
    {
        $reports = DB::table('weekly_reports')
            ->where('period_from', $weekFrom)
            ->get(['site_code', 'stage', 'return_reason', 'period_from'])
            ->keyBy('site_code');

        return DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name'])
            ->map(function ($s) use ($reports) {
                $r = $reports[$s->code] ?? null;
                if ($r && $r->stage !== 'Draft') {
                    return null;   // أُرسل
                }

                return [
                    'code'   => $s->code,
                    'name'   => $s->name,
                    // none = لم يُنشأ، returned = مُرجَع للحقل، late/draft = مسودة
                    'status' => $r ? WF::status($r) : 'none',
                ];
            })
            ->filter()
            ->values()
            ->all();
    }
}