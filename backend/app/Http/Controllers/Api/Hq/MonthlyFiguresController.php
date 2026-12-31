<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\Label;
use App\Support\MonthlyFigures as MF;
use App\Support\Xlsx;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * UC-37 / FR-65 إلى FR-68: الأرقام الشهرية للحقول — للقراءة فقط.
 * GET /hq/figures?mode=month|ytd|site&month=YYYY-MM&site=&domain=general|safety|health|environment
 * GET /hq/figures/export?… — نفس الجدول في ملف Excel (FR-68)
 * GET /hq/figures/series?key=القسم.السطر&month=YYYY-MM — بند واحد عبر أشهر السنة لكل حقل (للرسم)
 *
 * - month: شهر واحد، بعمود لكل حقل اعتُمد تقريره، وعمود للمجموع.
 * - ytd:   من بداية السنة لين الشهر المختار، بنفس الأعمدة.
 * - site:  حقل واحد عبر أشهر السنة لين الشهر المختار، بعمود لكل شهر وعمود للمجموع.
 * - الأرقام من التقارير الشهرية المعتمدة («مغلق») فقط، والحقل اللي ما اعتُمد تقريره
 *   ما يدخلش في المجموع، والجدول يقول إن المجموع جزئي (FR-66).
 * - المجاميع وLTIFR ومؤشر الشدة تتحسب من جديد من المجاميع، والنِّسب ما تتجمعش (FR-67).
 * - أهم المؤشرات مع التغيّر عن الشهر السابق، وحالة التقرير والتزامه بالموعد لكل حقل.
 *
 * ⚠️ افتراض: تصنيف البنود للمجالات (عام، سلامة، صحة، بيئة) من عندنا، والـ SRS ذكر أمثلة
 * «العام» بس (ساعات العمل وتصاريح العمل). شوف DOMAINS تحت.
 */
class MonthlyFiguresController extends Controller
{
    /** مجال كل قسم. الأسطر safety/environment/health داخل أي قسم تاخذ مجالها، وTotal يقعد «عام». */
    private const DOMAINS = [
        'ptw'                => 'general',
        'drills'             => 'general',
        'training_hours'     => 'general',
        'training_attendees' => 'general',
        'medical'            => 'health',
        'worked_hours'       => 'general',
        'injuries'           => 'safety',
        'ltifr'              => 'safety',
        'days_unfit'         => 'safety',
        'vehicles'           => 'safety',
        'spills'             => 'environment',
        'waste'              => 'environment',
        'radiation'          => 'health',
        'inspections'        => 'general',
        'hse_meetings'       => 'general',
        'ca_safety'          => 'safety',
        'ca_environment'     => 'environment',
        'ca_health'          => 'health',
    ];

    /** أهم المؤشرات (القسم 3.1) */
    private const KPIS = [
        'worked_hours'   => ['worked_hours.total'],
        'ltifr'          => ['ltifr.ltifr'],
        'severity_index' => ['ltifr.severity_index'],
        'training_hours' => ['training_hours.total'],
        'spills'         => ['spills.oil_count', 'spills.chemical_count', 'spills.water_count'],
        'outstanding'    => ['ca_safety.outstanding', 'ca_environment.outstanding', 'ca_health.outstanding'],
    ];

    public function index(Request $request): JsonResponse
    {
        return response()->json($this->build($request));
    }

    // GET /hq/figures/series: بند واحد عبر أشهر السنة، لكل حقل وللمجموع (الرسم البياني)
    public function series(Request $request): JsonResponse
    {
        $key = (string) $request->query('key', 'worked_hours.total');
        $valid = collect(MF::schema())->flatMap(fn ($s) => collect($s['rows'])->map(fn ($r) => $s['key'].'.'.$r['key']));
        abort_unless($valid->contains($key), 422, __('hseq.invalid_kpi'));

        $month = preg_match('/^\d{4}-\d{2}$/', (string) $request->query('month'))
            ? $request->query('month')
            : CarbonImmutable::now(MF::TZ)->startOfMonth()->subMonth()->format('Y-m');
        $year = substr($month, 0, 4);
        $months = collect(range(1, (int) substr($month, 5, 2)))->map(fn ($m) => sprintf('%s-%02d', $year, $m))->values();

        $sites = DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']);
        $rows = DB::table('monthly_reports')->where('stage', 'Closed')->where('is_archived', false)
            ->whereIn('month', $months)->get();

        $grid = [];   // [site][month] = قيم التقرير
        foreach ($rows as $r) {
            $grid[$r->site_code][$r->month] = $this->values($r);
        }

        return response()->json([
            'key'    => $key,
            'months' => $months,
            'sites'  => $sites->map(fn ($s) => [
                'code'   => $s->code,
                'name'   => $s->name,
                'values' => $months->map(fn ($m) => isset($grid[$s->code][$m]) ? ($grid[$s->code][$m][$key] ?? 0) : null)->all(),
            ])->filter(fn ($s) => collect($s['values'])->filter(fn ($v) => $v !== null)->isNotEmpty())->values(),
            // المجموع بالحساب من جديد (FR-67)، من الحقول المعتمدة في كل شهر
            'total'  => $months->map(function ($m) use ($grid, $key) {
                $list = collect($grid)->map(fn ($bySite) => $bySite[$m] ?? null)->filter()->values()->all();

                return $list ? ($this->sum($list)[$key] ?? 0) : null;
            })->all(),
        ]);
    }

    public function export(Request $request): JsonResponse|BinaryFileResponse
    {
                // أسماء البنود بلغة الملف المختارة (?lang=ar|en)، والعربي من اليمين لليسار
        $d = Label::deep(json_decode(json_encode($this->build($request)), true));
        if (count($d['columns']) === 0) {
            return response()->json(['message' => __('hseq.figures_empty')], 422);
        }

        $headers = array_merge([__('hseq.figures.item')], array_column($d['columns'], 'label'), [__('hseq.figures.total')]);
        $rows = [];
        foreach ($d['sections'] as $sec) {
            $rows[] = [$sec['title']];
            foreach ($sec['rows'] as $row) {
                $rows[] = array_merge(
                    ['   '.$row['label']],
                    array_map(fn ($c) => $row['values'][$c['key']] ?? null, $d['columns']),
                    [$row['total']],
                );
            }
        }
        if ($d['partial']) {
            $rows[] = [];
            $rows[] = [__('hseq.figures.partial_note', ['missing' => implode('، ', $d['missing'])])];
        }

        $file = Xlsx::write(__('hseq.figures.sheet'), $headers, $rows, app()->getLocale() === 'ar');

        DB::table('audit_logs')->insert([
            'user_id'      => $request->user()->id,
            'description'  => 'تصدير الأرقام الشهرية إلى Excel ('.$d['title'].')',
            'is_automatic' => false,
            'at'           => now(),
        ]);

        return response()->download($file, 'HSEQ-Monthly-Figures-'.$d['file'].'.xlsx', [
            'Content-Type' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ])->deleteFileAfterSend();
    }

    // ---------------------------------------------------------------

    private function build(Request $request): array
    {
        $mode = in_array($request->query('mode'), ['month', 'ytd', 'site'], true) ? $request->query('mode') : 'month';
        $domain = in_array($request->query('domain'), ['general', 'safety', 'health', 'environment'], true) ? $request->query('domain') : null;

        // الشهر المختار: آخر شهر انتهى لو ما تحددش
        $month = preg_match('/^\d{4}-\d{2}$/', (string) $request->query('month'))
            ? $request->query('month')
            : CarbonImmutable::now(MF::TZ)->startOfMonth()->subMonth()->format('Y-m');
        $year = substr($month, 0, 4);
        $yearMonths = collect(range(1, (int) substr($month, 5, 2)))->map(fn ($m) => sprintf('%s-%02d', $year, $m));

        $sites = DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']);
        $site = $mode === 'site' ? ($sites->firstWhere('code', $request->query('site')) ?? $sites->first()) : null;

        // التقارير الشهرية المعتمدة للفترة
        $approved = DB::table('monthly_reports')
            ->where('stage', 'Closed')
            ->where('is_archived', false)
            ->whereIn('month', $mode === 'month' ? [$month] : $yearMonths)
            ->when($site, fn ($q) => $q->where('site_code', $site->code))
            ->get()
            ->map(fn ($r) => ['site' => $r->site_code, 'month' => $r->month, 'values' => $this->values($r)]);

        // الأعمدة
        if ($mode === 'site') {
            $columns = $yearMonths->map(fn ($m) => ['key' => $m, 'label' => $m])->values()->all();
            $byColumn = $approved->groupBy('month')->map(fn (Collection $g) => $g->first()['values']);
            $missing = $yearMonths->reject(fn ($m) => $byColumn->has($m))->values()->all();
        } else {
            // الحقل يدخل بأشهره المعتمدة بس. في «من بداية السنة»، الحقل اللي ناقصه أشهر يدخل،
            // لكن يتذكر في «الناقص» بعدد أشهره الناقصة، والمجموع يتبيّن إنه جزئي.
            $need = $mode === 'month' ? 1 : $yearMonths->count();
            $bySite = $approved->groupBy('site');
            $columns = $sites->filter(fn ($s) => $bySite->has($s->code))
                ->map(fn ($s) => ['key' => $s->code, 'label' => $s->name])->values()->all();
            $byColumn = $bySite->map(fn (Collection $g) => $this->sum($g->pluck('values')->all()));
            $missing = $sites->map(function ($s) use ($bySite, $need, $mode) {
                $have = $bySite->has($s->code) ? $bySite[$s->code]->count() : 0;
                if ($have >= $need) {
                    return null;
                }

                return $mode === 'month' || $have === 0 ? $s->name : $s->name.' ('.__('hseq.figures.months_missing', ['n' => $need - $have]).')';
            })->filter()->values()->all();
        }

        $total = $this->sum($byColumn->values()->all());

        // البنود بترتيب ملف الشركة، مع تصفية المجال
        $sections = [];
        foreach (MF::schema() as $sec) {
            $rows = [];
            foreach ($sec['rows'] as $row) {
                $d = in_array($row['key'], ['safety', 'environment', 'health'], true) ? $row['key'] : self::DOMAINS[$sec['key']];
                if ($domain && $d !== $domain) {
                    continue;
                }
                $k = $sec['key'].'.'.$row['key'];
                $rows[] = [
                    'key'     => $k,
                    'label'   => $row['label'],
                    'domain'  => $d,
                    'source'  => $row['source'],
                    'values'  => collect($columns)->mapWithKeys(fn ($c) => [$c['key'] => $byColumn->get($c['key'])[$k] ?? null])->all(),
                    'total'   => count($columns) ? ($total[$k] ?? null) : null,
                ];
            }
            if ($rows) {
                $sections[] = ['key' => $sec['key'], 'title' => $sec['title'], 'rows' => $rows];
            }
        }

        // حالة التقرير الشهري لكل حقل والتزامه بالموعد (للشهر المختار)
        $reports = DB::table('monthly_reports')->where('month', $month)->where('is_archived', false)->get()->keyBy('site_code');
        $status = $sites->map(function ($s) use ($reports, $month) {
            $r = $reports->get($s->code);

            return [
                'code'    => $s->code,
                'name'    => $s->name,
                'id'      => $r && ! in_array($r->stage, ['Draft', 'SiteReview'], true) ? $r->id : null,
                'stage'   => $r?->stage,
                'status'  => match (true) {
                    $r && $r->stage === 'Closed'                                                                => 'approved',
                    $r && in_array($r->stage, ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval'], true) => 'in_stage',
                    $r && $r->stage === 'SiteReview'                                                            => 'site',
                    MF::isLate($month)                                                                          => 'late',
                    default                                                                                     => 'not_sent',
                },
                // في الموعد = أُرسل بدون سبب تأخير
                'on_time' => $r && $r->stage !== 'Draft' ? trim((string) $r->late_reason) === '' : null,
            ];
        })->values();

        return [
            'mode'     => $mode,
            'month'    => $month,
            'year'     => $year,
            'domain'   => $domain,
            'site'     => $site?->code,
            'sites'    => $sites,
            'title'    => $mode === 'site' ? "{$site->name} {$year}" : ($mode === 'ytd' ? "YTD {$month}" : $month),
            'file'     => $mode === 'site' ? "{$site->code}-{$year}" : ($mode === 'ytd' ? "YTD-{$month}" : $month),
            'columns'  => $columns,
            'sections' => $sections,
            'partial'  => count($missing) > 0,
            'missing'  => $missing,
            'kpis'     => $mode === 'month' ? $this->kpis($total, $byColumn, $month) : null,
            'status'   => $status,
        ];
    }

    /** قيم تقرير شهري معتمد: اليدوي + الأسبوعي المثبّت + البلاغات + المحسوب */
    private function values(object $r): array
    {
        $weekly = json_decode((string) $r->weekly_sums, true) ?: MF::weeklySums($r->site_code, $r->month);
        [$cases] = MF::fromCases($r->site_code, $r->month);
        $v = MF::manualValues($r) + $weekly + $cases;

        return $v + MF::computed($v);
    }

    /** جمع البنود غير المحسوبة، وبعدها حساب المجاميع والنسب من جديد (FR-67) */
    private function sum(array $list): array
    {
        $computed = collect(MF::schema())->flatMap(fn ($s) => collect($s['rows'])
            ->filter(fn ($r) => $r['source'] === 'C')->map(fn ($r) => $s['key'].'.'.$r['key']))->all();

        $out = [];
        foreach ($list as $v) {
            foreach ($v as $k => $x) {
                if (in_array($k, $computed, true) || $x === null) {
                    continue;
                }
                $out[$k] = ($out[$k] ?? 0) + (float) $x;
            }
        }

        return $out + MF::computed($out);
    }

    /**
     * أهم المؤشرات مع التغيّر عن الشهر السابق.
     * التغيّر يتحسب على الحقول المعتمدة في الشهرين مع بعض بس، باش ما نقارنوش حقلين بحقل.
     */
    private function kpis(array $total, Collection $byColumn, string $month): array
    {
        $prevYm = MF::monthStart($month)->subMonth()->format('Y-m');
        $prevRows = DB::table('monthly_reports')->where('stage', 'Closed')->where('is_archived', false)
            ->where('month', $prevYm)->whereIn('site_code', $byColumn->keys())->get();
        $both = $prevRows->pluck('site_code')->all();
        $prevTotal = $prevRows->isEmpty() ? null : $this->sum($prevRows->map(fn ($r) => $this->values($r))->all());
        $nowSame = $this->sum($byColumn->only($both)->values()->all());

        $pick = fn (?array $v, array $keys) => $v === null ? null
            : (count($keys) === 1 ? ($v[$keys[0]] ?? null) : array_sum(array_map(fn ($k) => (float) ($v[$k] ?? 0), $keys)));

        $out = [];
        foreach (self::KPIS as $name => $keys) {
            $now = $pick($total ?: null, $keys);
            $before = $pick($prevTotal, $keys);
            $same = $pick($nowSame ?: null, $keys);
            $out[] = [
                'key'    => $name,
                'value'  => $now,
                'prev'   => $before,
                'change' => $same !== null && $before !== null && (float) $before != 0.0
                    ? round(((float) $same - (float) $before) / abs((float) $before) * 100, 1)
                    : null,
            ];
        }

        return $out;
    }
}
