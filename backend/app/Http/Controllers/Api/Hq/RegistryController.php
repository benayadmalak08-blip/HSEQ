<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use App\Support\WeeklyFigures as WF;
use App\Support\Xlsx;
use Illuminate\Database\Query\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * UC-21 / FR-88، FR-89: سجل البلاغات — سجل واحد لبلاغات كل الحقول بعد وصولها إلى الإدارة.
 * UC-52 / FR-90: تصدير النتائج المعروضة (بنفس البحث والتصفية) إلى Excel.
 *
 * - البحث: بالرقم أو العنوان أو الوصف.
 * - التصفية: الحقل، والمجال، والحالة (مفتوحة = غير «مغلق»، مغلقة = «مغلق»).
 * - المؤرشف لا يظهر هنا، مكانه الأرشيف (BR-09).
 * - للقراءة فقط: لا يتغيّر شيء في البلاغات.
 */
class RegistryController extends Controller
{
    private const PER_PAGE = 25;
    private const DOMAINS = ['Safety', 'Health', 'Environment'];
    private const STATUSES = ['open', 'closed'];

    // GET /hq/registry?q=&site=&domain=&status=&page=
    public function index(Request $request): JsonResponse
    {
        $query = $this->filtered($request);
        $total = (clone $query)->count();
        $page = max(1, (int) $request->query('page', 1));

        $items = $query->orderByDesc('c.event_date')->orderByDesc('c.id')
            ->forPage($page, self::PER_PAGE)
            ->get()
            ->map(fn ($c) => $this->row($c));

        return response()->json([
            'total'    => $total,
            'page'     => $page,
            'per_page' => self::PER_PAGE,
            'sites'    => DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']),
            'items'    => $items,
        ]);
    }

    // GET /hq/registry/export?q=&site=&domain=&status= — نفس النتائج في ملف Excel
    public function export(Request $request): JsonResponse|BinaryFileResponse
    {
        $rows = $this->filtered($request)->orderByDesc('c.event_date')->orderByDesc('c.id')->get();

        // 2أ: لا نتائج ← لا ملف
        if ($rows->isEmpty()) {
            return response()->json(['message' => __('hseq.registry_empty')], 422);
        }

        $h = fn (string $k) => __("hseq.registry.col.{$k}");
        $headers = array_map($h, ['ref', 'date', 'time', 'site', 'type', 'domain', 'title', 'description', 'event_site',
            'location', 'golden_rule', 'department', 'likelihood', 'severity', 'score', 'risk',             'location', 'golden_rule', 'department', 'likelihood', 'severity', 'score', 'risk', 'stage', 'status', 'actions', 'imported',
            'equipment', 'contractor', 'activity', 'event_dept', 'outcome', 'action', 'due', 'closed_on']);

        // أول إجراء تصحيحي لكل بلاغ (نصه وموعده وتاريخ إقفاله)، باش الملف يرجع يتستورد كامل (UC-23)
        $first = DB::table('case_actions')->whereIn('case_id', $rows->pluck('id'))
            ->orderBy('type')->orderBy('id')->get(['case_id', 'description', 'due_date', 'closed_at'])
            ->unique('case_id')->keyBy('case_id');

        $data = $rows->map(function ($c) use ($first) {
            $r = $this->row($c);
            $a = $first[$c->id] ?? null;
            return [
                $c->reference_no,
                $c->event_date,
                $c->event_time ? substr($c->event_time, 0, 5) : null,
                $c->site_name,
                $c->type_name,
                $c->domain ? __("hseq.registry.domain.{$c->domain}") : null,
                $c->title,
                $c->description,
                $c->event_site,
                $c->location,
                $c->golden_rule,
                $c->department,
                $c->likelihood !== null ? (int) $c->likelihood : null,
                $c->severity !== null ? (int) $c->severity : null,
                $r['risk_score'],
                $r['risk_level'] ? __("hseq.registry.risk.{$r['risk_level']}") : null,
                __("hseq.registry.stage.{$c->stage}"),
                __('hseq.registry.status.'.($c->stage === 'Closed' ? 'closed' : 'open')),
                (int) $c->actions_count,
                $c->is_imported ? __('hseq.registry.yes') : null,
                                $c->equipment,
                $c->contractor_name,
                $c->activity,
                $c->event_department,
                $c->potential_outcome,
                $a?->description,
                $a?->due_date ? substr((string) $a->due_date, 0, 10) : null,
                $a?->closed_at ? substr((string) $a->closed_at, 0, 10) : null,
            ];
        })->all();

        $file = Xlsx::write(__('hseq.registry.sheet'), $headers, $data, app()->getLocale() === 'ar');

        DB::table('audit_logs')->insert([
            'user_id'      => $request->user()->id,
            'description'  => 'تصدير سجل البلاغات إلى Excel ('.count($data).' بلاغ)',
            'is_automatic' => false,
            'at'           => now(),
        ]);

        return response()->download($file, 'HSEQ-Registry-'.now()->format('Y-m-d').'.xlsx', [
            'Content-Type' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ])->deleteFileAfterSend();
    }

    // ---------------------------------------------------------------

    /** البلاغات بعد البحث والتصفية */
    private function filtered(Request $request): Builder
    {
        $q = trim((string) $request->query('q', ''));
        $site = $request->query('site');
        $domain = $request->query('domain');
        $status = $request->query('status');
        $date = fn (string $k) => preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) $request->query($k)) ? $request->query($k) : null;
        $from = $date('from');
        $to = $date('to');
        return DB::table('cases as c')
            ->join('sites as s', 's.code', '=', 'c.site_code')
            ->leftJoin('case_types as ct', 'ct.code', '=', 'c.case_type_code')
            ->leftJoin('golden_rules as g', 'g.id', '=', 'c.golden_rule_id')
            ->leftJoin('departments as d', 'd.id', '=', 'c.concerned_department_id')
                        ->leftJoin('departments as ed', 'ed.id', '=', 'c.event_department_id')
            ->whereIn('c.stage', WF::AT_HQ)
            ->where('c.is_archived', false)
            ->when($q !== '', fn ($w) => $w->where(fn ($x) => $x
                ->where('c.reference_no', 'like', "%{$q}%")
                ->orWhere('c.title', 'like', "%{$q}%")
                ->orWhere('c.description', 'like', "%{$q}%")))
            ->when($site, fn ($w) => $w->where('c.site_code', $site))
            ->when(in_array($domain, self::DOMAINS, true), fn ($w) => $w->where('c.domain', $domain))
            ->when(in_array($status, self::STATUSES, true), fn ($w) => $status === 'closed'
                ? $w->where('c.stage', 'Closed')
                : $w->where('c.stage', '!=', 'Closed'))
                            ->when($from, fn ($w) => $w->whereDate('c.event_date', '>=', $from))
            ->when($to, fn ($w) => $w->whereDate('c.event_date', '<=', $to))
            ->select([
                'c.id', 'c.reference_no', 'c.site_code', 's.name as site_name', 'c.case_type_code as type', 'ct.name as type_name',
                'c.domain', 'c.title', 'c.description', 'c.event_date', 'c.event_time', 'c.event_site', 'c.location',
                'g.name as golden_rule', 'd.name as department',                'c.equipment', 'c.contractor_name', 'c.activity', 'ed.name as event_department', 'c.potential_outcome', 'c.likelihood', 'c.severity', 'c.stage', 'c.is_imported',
            ])
            ->selectSub(fn ($s) => $s->from('case_actions')->selectRaw('COUNT(*)')->whereColumn('case_id', 'c.id'), 'actions_count');
    }

    /** صف السجل كما تعرضه الشاشة */
    private function row(object $c): array
    {
        $score = $c->likelihood && $c->severity ? RiskLevel::score((int) $c->likelihood, (int) $c->severity) : null;

        return [
            'id'           => $c->id,
            'reference_no' => $c->reference_no,
            'event_date'   => $c->event_date,
            'site_code'    => $c->site_code,
            'site'         => $c->site_name,
            'type'         => $c->type,
            'domain'       => $c->domain,
            'title'        => $c->title,
            'golden_rule'  => $c->golden_rule,
            'risk_score'   => $score,
            'risk_level'   => $score ? RiskLevel::level($score) : null,
            'stage'        => $c->stage,
            'is_imported'  => (bool) $c->is_imported,
        ];
    }
}