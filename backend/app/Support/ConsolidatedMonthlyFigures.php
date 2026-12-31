<?php

namespace App\Support;

use App\Support\MonthlyFigures as MF;
use App\Support\WeeklyFigures as WF;
use Illuminate\Support\Facades\DB;

/**
 * التقرير الشهري المجمّع (HSEQ-MR) — حسب نموذج الشركة HSEQ-MR- JAN 2026:
 *  1  أنشطة كل حقل (Contract Area)      يدوي: يُعبّأ أوّليًا من «ملخص الأنشطة» في تقرير الحقل الشهري المعتمد، ويصيغه الأخصائي
 *  2  Accidents, Oil leak & water leak, Shutdown   آلي من البلاغات (العدد + وصف كل حادث)
 *  3  Work permits issued during the month          آلي من الأرقام الشهرية (PTW ALL)
 *  4  Meetings & Training hours                     آلي من الأرقام الشهرية
 * الحقل اللي ما اعتُمدش تقريره الشهري ما يدخلش في 3 و4 (يظهر في «الناقصة»).
 */
class ConsolidatedMonthlyFigures
{
    /** ترتيب الحقول واسمها في نموذج الشركة */
    public const AREAS = [
        'MCX'    => 'Mellitah complex',
        'Wafa'   => 'Contract area NC169A (Wafa field)',
        'SPF'    => 'Contract area NC41 (Sabratha platform)',
        'A100'   => 'Contract Area A & B',
        'Elfeel' => 'Contract Area E',
        'Bouri'  => 'Contract Area C',
    ];

    /** الموعد: يوم 10 من الشهر التالي (A-12، FR-131) — مختلف عن موعد تقرير الحقل الشهري */
    public static function dueDate(string $ym): string
    {
        return MF::monthStart($ym)->addMonth()->day(10)->toDateString();
    }

    public static function isLate(string $ym): bool
    {
        return \Carbon\CarbonImmutable::now(MF::TZ)->greaterThan(\Carbon\CarbonImmutable::parse(self::dueDate($ym), MF::TZ)->endOfDay());
    }

    /** HSEQ-MR-JAN-2026 */
    public static function reference(string $ym): string
    {
        return 'HSEQ-MR-'.strtoupper(MF::monthStart($ym)->format('M')).'-'.substr($ym, 0, 4);
    }

    public static function coverage(string $ym): array
    {
        $sites = DB::table('sites')->where('is_active', true)->get(['code', 'name']);
        $closed = DB::table('monthly_reports')->where('month', $ym)->where('stage', 'Closed')->pluck('id', 'site_code');
        $stage = DB::table('monthly_reports')->where('month', $ym)->pluck('stage', 'site_code');

        return [
            'included' => $sites->filter(fn ($s) => isset($closed[$s->code]))->values(),
            'missing'  => $sites->reject(fn ($s) => isset($closed[$s->code]))
                ->map(fn ($s) => ['code' => $s->code, 'name' => $s->name, 'stage' => $stage[$s->code] ?? null])->values(),
            'total'    => $sites->count(),
        ];
    }

    /** القسم 1 أوّليًا: ملخص الأنشطة من تقرير كل حقل شهري معتمد */
    public static function draftActivities(string $ym): array
    {
        $rows = DB::table('monthly_reports')->where('month', $ym)->where('stage', 'Closed')->pluck('activities_summary', 'site_code');
        $out = [];
        foreach (self::AREAS as $code => $_) {
            $out[$code] = trim((string) ($rows[$code] ?? ''));
        }

        return $out;
    }

    /** الأقسام الآلية 2–4 */
    public static function build(string $ym): array
    {
        $start = MF::monthStart($ym);
        $end = $start->endOfMonth();
        $cov = self::coverage($ym);
        $in = $cov['included']->pluck('code')->all();
        $names = DB::table('sites')->pluck('name', 'code');

        // 2) الحوادث والتسربات والإيقاف (من البلاغات اللي وصلت الإدارة)
        $inc = DB::table('cases as c')->leftJoin('incident_details as i', 'i.case_id', '=', 'c.id')
            ->whereIn('c.stage', WF::AT_HQ)->where('c.case_type_code', 'INC')
            ->whereBetween('c.event_date', [$start->toDateString(), $end->toDateString()])
            ->orderBy('c.event_date')->orderBy('c.event_time')
            ->get(['c.reference_no', 'c.site_code', 'c.title', 'c.description', 'c.event_date', 'c.event_time',
                'i.incident_type', 'i.spilled_material', 'i.caused_shutdown']);

        $incidents = [];
        foreach (self::AREAS as $code => $area) {
            $list = $inc->where('site_code', $code);
            $leak = $list->filter(fn ($c) => $c->incident_type === 'Oil leak'
                || ($c->incident_type === 'Environmental incident' && in_array($c->spilled_material, ['Oil', 'Water'], true)));
            $incidents[] = [
                'code'     => $code,
                'area'     => $area,
                'site'     => $names[$code] ?? $code,
                'incidents' => $list->count(),
                'leaks'    => $leak->count(),
                'shutdown' => $list->filter(fn ($c) => (bool) $c->caused_shutdown)->count(),
                'items'    => $list->map(fn ($c) => [
                    'reference_no' => $c->reference_no,
                    'date'         => substr((string) $c->event_date, 0, 10),
                    'time'         => $c->event_time ? substr((string) $c->event_time, 0, 5) : null,
                    'title'        => $c->title,
                    'description'  => $c->description,
                ])->values()->all(),
            ];
        }

        // 3) و 4) من الأرقام الشهرية للحقول المعتمدة
        $reports = DB::table('monthly_reports')->where('month', $ym)->where('stage', 'Closed')
            ->whereIn('site_code', $in ?: ['-'])->get()->keyBy('site_code');
        $rows = [];
        foreach (self::AREAS as $code => $area) {
            $r = $reports[$code] ?? null;
            $v = $r ? self::values($r) : null;
            $rows[] = [
                'code'     => $code,
                'area'     => $area,
                'included' => (bool) $r,
                'permits'  => $v ? (int) ($v['ptw.ptw_all'] ?? 0) : null,
                'meetings' => $v ? (int) ($v['hse_meetings.meetings_number'] ?? 0) : null,
                'training' => $v ? round((float) ($v['training_hours.total'] ?? 0), 1) : null,
            ];
        }
        $sum = fn (string $k) => collect($rows)->sum(fn ($x) => (float) ($x[$k] ?? 0));

        return [
            'month'       => $ym,
            'from'        => $start->toDateString(),
            'to'          => $end->toDateString(),
            'included'    => $cov['included'],
            'missing'     => $cov['missing'],
            'sites_total' => $cov['total'],
            'incidents'   => $incidents,
            'figures'     => $rows,
            'totals'      => ['permits' => (int) $sum('permits'), 'meetings' => (int) $sum('meetings'), 'training' => round($sum('training'), 1)],
        ];
    }

    /** نفس حساب صفحة الأرقام الشهرية: اليدوي + المجموع من الأسبوعي + البلاغات + المحسوب */
    private static function values(object $r): array
    {
        $weekly = json_decode((string) $r->weekly_sums, true) ?: MF::weeklySums($r->site_code, $r->month);
        [$cases] = MF::fromCases($r->site_code, $r->month);
        $v = MF::manualValues($r) + $weekly + $cases;

        return $v + MF::computed($v);
    }
}