<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\TableRow;
use App\Support\WeeklyFigures as WF;
use Carbon\CarbonImmutable;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * التقرير الأسبوعي للحقل (UC-17، FR-47 إلى FR-52، FR-131).
 * تقرير واحد للحقل في الأسبوع (من الأحد إلى السبت)، ينشئه الأخصائي بنفسه.
 */
class WeeklyReportController extends Controller
{
    // GET /weekly-reports: تقارير الحقل التي أُنشئت، الأحدث أولًا، مع عدد كل حالة
    public function index(Request $request): JsonResponse
    {
        $rows = DB::table('weekly_reports')
            ->where('site_code', $request->user()->site_code)
            ->orderByDesc('period_from')
            ->get(['id', 'reference_no', 'period_from', 'period_to', 'stage', 'return_reason', 'updated_at']);

        $counts = ['all' => 0, 'draft' => 0, 'late' => 0, 'returned' => 0, 'sent' => 0];
        $items = [];
        foreach ($rows as $r) {
            $from = CarbonImmutable::parse($r->period_from, WF::TZ);
            $status = WF::status($r);
            $counts['all']++;
            $counts[$status]++;
            [$weekNo] = WF::weekNumber($from);

            $items[] = [
                'id'            => $r->id,
                'reference_no'  => $r->reference_no,
                'week_no'       => $weekNo,
                'period_from'   => $from->toDateString(),
                'period_to'     => substr((string) $r->period_to, 0, 10),
                'due_date'      => WF::dueDate($from)->toDateString(),
                'stage'         => $r->stage,
                'status'        => $status,
                'return_reason' => $status === 'returned' ? $r->return_reason : null,
                'updated_at'    => $r->updated_at,
            ];
        }

        return response()->json(['items' => $items, 'counts' => $counts]);
    }

    // GET /weekly-reports/period?date=YYYY-MM-DD: الأسبوع الذي فيه هذا اليوم، قبل الإنشاء
    public function period(Request $request): JsonResponse
    {
        $from = $this->weekOf($request);
        $existing = $this->find($request->user()->site_code, $from);

        return response()->json($this->periodInfo($request->user()->site_code, $from) + [
            'existing_id' => $existing?->id,
        ]);
    }

    // POST /weekly-reports {date}: إنشاء تقرير الأسبوع مسودة (UC-17 خطوة 2، FR-51)
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        $from = $this->weekOf($request);

        // FR-51: لا يُنشأ تقرير ثانٍ للأسبوع نفسه ← نُرجع رقم الموجود ليفتحه التطبيق
        if ($existing = $this->find($user->site_code, $from)) {
            return response()->json([
                'message'     => __('hseq.report_exists'),
                'existing_id' => $existing->id,
            ], 409);
        }

        try {
            $id = DB::table('weekly_reports')->insertGetId(TableRow::make('weekly_reports', [
                'reference_no' => WF::reference($user->site_code, $from),
                'site_code'    => $user->site_code,
                'created_by'   => $user->id,
                'period_from'  => $from->toDateString(),
                'period_to'    => $from->addDays(6)->toDateString(),
                'stage'        => 'Draft',
                'is_archived'  => false,
            ] + WF::emptyColumns()));
        } catch (UniqueConstraintViolationException) {
            // طلبان في اللحظة نفسها: الأول أنشأه
            $existing = $this->find($user->site_code, $from);

            return response()->json([
                'message'     => __('hseq.report_exists'),
                'existing_id' => $existing?->id,
            ], 409);
        }

        DB::table('audit_logs')->insert([
            'user_id'      => $user->id,
            'description'  => 'إنشاء التقرير الأسبوعي ' . WF::reference($user->site_code, $from) . ' مسودة',
            'is_automatic' => false,
            'at'           => now(),
        ]);

        return response()->json($this->payload(DB::table('weekly_reports')->find($id)), 201);
    }

    // GET /weekly-reports/{id}: التقرير كاملًا (مسودة للتعديل، أو مُرسل للاطلاع، مسار 1ب)
    public function show(Request $request, int $id): JsonResponse
    {
        return response()->json($this->payload($this->mine($request, $id)));
    }

    // PUT /weekly-reports/{id}: حفظ الأقسام اليدوية مسودة
    public function update(Request $request, int $id): JsonResponse
    {
        $row = $this->editable($request, $id);
        $data = $request->validate(WF::rules());

        DB::transaction(function () use ($row, $data) {
            $cols = [];
            foreach (array_keys(WF::schema()) as $s) {
                $cols[$s] = json_encode(WF::fill($s, $data[$s] ?? []));
            }
            $cols['activities'] = json_encode(WF::fillActivities($data['activities'] ?? []), JSON_UNESCAPED_UNICODE);
            $cols['updated_at'] = now();

            DB::table('weekly_reports')->where('id', $row->id)->update($cols);

            // القسم 8: تُستبدل الصفوف كلها بما أرسله التطبيق
            DB::table('equipment_out_of_service')->where('weekly_report_id', $row->id)->delete();
            foreach ($data['equipment'] ?? [] as $e) {
                DB::table('equipment_out_of_service')->insert(TableRow::make('equipment_out_of_service', [
                    'weekly_report_id'    => $row->id,
                    'description'         => trim($e['description']),
                    'out_of_service_date' => $e['out_of_service_date'],
                    'remarks'             => trim($e['remarks']),
                ]));
            }
        });

        return response()->json($this->payload(DB::table('weekly_reports')->find($row->id)));
    }

    // POST /weekly-reports/{id}/submit {late_reason?}: الإرسال لمنسق HSEQ – الحقل (UC-17 خطوات 5 إلى 8)
    public function submit(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->editable($request, $id);
        $data = $request->validate(['late_reason' => ['nullable', 'string', 'max:2000']]);
        $user = $request->user();
        $from = CarbonImmutable::parse($row->period_from, WF::TZ);

        // FR-49، مسار 6أ: لا يُرسل وقسم أنشطة HSEQ فارغ
        if (WF::activitiesEmpty(WF::fillActivities($row->activities))) {
            throw ValidationException::withMessages(['activities' => __('hseq.activities_required')]);
        }

        // مسار 5أ: فات الموعد ← سبب التأخير
        $late = WF::isLate($from);
        $reason = trim((string) ($data['late_reason'] ?? ''));
        if ($late && $reason === '') {
            throw ValidationException::withMessages(['late_reason' => __('hseq.late_reason_required')]);
        }

        $ref = $row->reference_no ?: WF::reference($row->site_code, $from);

        DB::transaction(function () use ($row, $user, $ref, $late, $reason, $notifier) {
            DB::table('weekly_reports')->where('id', $row->id)->update([
                'reference_no'  => $ref,
                'stage'         => 'SiteReview',
                'late_reason'   => $late ? $reason : null,
                'return_reason' => null,
                'updated_at'    => now(),
            ]);

            DB::table('stage_transitions')->insert([
                'subject_type' => 'weekly_report',
                'subject_id'   => $row->id,
                'from_stage'   => 'Draft',
                'to_stage'     => 'SiteReview',
                'user_id'      => $user->id,
                'note'         => $late ? $reason : null,
                'is_automatic' => false,
                'at'           => now(),
            ]);

            DB::table('audit_logs')->insert([
                'user_id'      => $user->id,
                'description'  => "إرسال التقرير الأسبوعي {$ref} إلى مراجعة منسق HSEQ – الحقل",
                'is_automatic' => false,
                'at'           => now(),
            ]);

            $notifier->newWeeklyReport($row->id, $ref, $row->site_code);
        });

        return response()->json($this->payload(DB::table('weekly_reports')->find($row->id)));
    }

    // ---------------------------------------------------------------

    /** الأحد الذي يبدأ به أسبوع التاريخ المرسل (لا يُقبل أسبوع لم يبدأ بعد) */
    private function weekOf(Request $request): CarbonImmutable
    {
        $data = $request->validate(['date' => ['required', 'date_format:Y-m-d']]);
        $from = WF::weekStart(CarbonImmutable::parse($data['date'], WF::TZ));

        if ($from->greaterThan(CarbonImmutable::now(WF::TZ))) {
            throw ValidationException::withMessages(['date' => __('hseq.week_future')]);
        }

        return $from;
    }

    private function find(string $site, CarbonImmutable $from): ?object
    {
        return DB::table('weekly_reports')
            ->where('site_code', $site)
            ->whereDate('period_from', $from->toDateString())
            ->first();
    }

    private function periodInfo(string $site, CarbonImmutable $from): array
    {
        [$weekNo, $year] = WF::weekNumber($from);

        return [
            'week_no'      => $weekNo,
            'year'         => $year,
            'period_from'  => $from->toDateString(),
            'period_to'    => $from->addDays(6)->toDateString(),
            'due_date'     => WF::dueDate($from)->toDateString(),
            'is_late'      => WF::isLate($from),
            'reference_no' => WF::reference($site, $from),
        ];
    }

    /** تقرير من حقل المستخدم */
    protected function mine(Request $request, int $id): object
    {
        $row = DB::table('weekly_reports')
            ->where('id', $id)
            ->where('site_code', $request->user()->site_code)
            ->first();

        abort_if(! $row, 404);

        return $row;
    }

    /** تقرير من حقل المستخدم، وفي مرحلة «مسودة» فقط */
    private function editable(Request $request, int $id): object
    {
        $row = $this->mine($request, $id);
        if ($row->stage !== 'Draft') {
            abort(response()->json(['message' => __('hseq.report_locked')], 422));
        }

        return $row;
    }

    protected function payload(object $row): array
    {
        $from = CarbonImmutable::parse($row->period_from, WF::TZ);
        $to = CarbonImmutable::parse($row->period_to, WF::TZ);
        [$weekNo] = WF::weekNumber($from);

        $manual = [];
        foreach (array_keys(WF::schema()) as $s) {
            $manual[$s] = WF::fill($s, $row->{$s} ?? null);
        }

        $equipment = DB::table('equipment_out_of_service')
            ->where('weekly_report_id', $row->id)
            ->orderBy('id')
            ->get(['id', 'description', 'out_of_service_date', 'remarks'])
            ->map(fn ($e) => [
                'id'                  => $e->id,
                'description'         => $e->description,
                'out_of_service_date' => substr((string) $e->out_of_service_date, 0, 10),
                'remarks'             => $e->remarks,
            ]);

        return [
            'id'            => $row->id,
            'reference_no'  => $row->reference_no ?: WF::reference($row->site_code, $from),
            'week_no'       => $weekNo,
            'site_code'     => $row->site_code,
            'period_from'   => $from->toDateString(),
            'period_to'     => $to->toDateString(),
            'due_date'      => WF::dueDate($from)->toDateString(),
            'is_late'       => $row->stage === 'Draft' && WF::isLate($from),
            'stage'         => $row->stage,
            'status'        => WF::status($row),
            'editable'      => $row->stage === 'Draft' && auth()->user()?->role === 'SiteReportsSpecialist',   // المنسق يطّلع فقط
            'late_reason'   => $row->late_reason,
            'return_reason' => $row->return_reason,
            'schema'        => WF::schemaForApp(),
            'manual'        => $manual,
            'activities'    => WF::fillActivities($row->activities),
            'equipment'     => $equipment,
            'auto'          => WF::auto($row->site_code, $from, $to),
        ];
    }
}