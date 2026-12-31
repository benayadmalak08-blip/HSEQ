<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\MonthlyFigures as MF;
use App\Support\TableRow;
use App\Support\WeeklyFigures;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * التقرير الشهري للحقل (UC-36، FR-55 إلى FR-64، FR-131).
 * تقرير واحد للحقل في الشهر، ينشئه أخصائي التقارير – الحقل بعد انتهاء الشهر.
 */
class MonthlyReportController extends Controller
{
    // GET /monthly-reports: تقارير الحقل التي أُنشئت، الأحدث أولًا، مع عدد كل حالة
    public function index(Request $request): JsonResponse
    {
        $rows = DB::table('monthly_reports')
            ->where('site_code', $request->user()->site_code)
            ->orderByDesc('month')
            ->get(['id', 'reference_no', 'month', 'stage', 'return_reason']);

        $counts = ['all' => 0, 'draft' => 0, 'late' => 0, 'returned' => 0, 'sent' => 0];
        $items = [];
        foreach ($rows as $r) {
            $status = $this->status($r);
            $counts['all']++;
            $counts[$status]++;
            $items[] = [
                'id'            => $r->id,
                'reference_no'  => $r->reference_no,
                'month'         => $r->month,
                'due_date'      => MF::dueDate($r->month)->toDateString(),
                'stage'         => $r->stage,
                'status'        => $status,
                'return_reason' => $status === 'returned' ? $r->return_reason : null,
            ];
        }

        return response()->json(['items' => $items, 'counts' => $counts]);
    }

    // GET /monthly-reports/period?month=YYYY-MM: معلومات الشهر قبل الإنشاء
    public function period(Request $request): JsonResponse
    {
        $ym = $this->monthOf($request);
        $site = $request->user()->site_code;
        $existing = $this->find($site, $ym);

        return response()->json([
            'month'        => $ym,
            'due_date'     => MF::dueDate($ym)->toDateString(),
            'is_late'      => MF::isLate($ym),
            'reference_no' => MF::reference($site, $ym),
            'existing_id'  => $existing?->id,
            'weeks'        => MF::weeks($site, $ym),   // مسار 2أ: الأسابيع غير المعتمدة
        ]);
    }

    // POST /monthly-reports {month}: إنشاء التقرير مسودة (FR-56: واحد في الشهر)
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        $ym = $this->monthOf($request);

        if ($existing = $this->find($user->site_code, $ym)) {
            return response()->json(['message' => __('hseq.report_exists'), 'existing_id' => $existing->id], 409);
        }

        try {
            $id = DB::table('monthly_reports')->insertGetId(TableRow::make('monthly_reports', [
                'reference_no' => MF::reference($user->site_code, $ym),
                'site_code'    => $user->site_code,
                'created_by'   => $user->id,
                'month'        => $ym,
                'stage'        => 'Draft',
                'is_archived'  => false,
                'created_at'   => now(),
                'updated_at'   => now(),
            ]));
        } catch (UniqueConstraintViolationException) {
            $existing = $this->find($user->site_code, $ym);

            return response()->json(['message' => __('hseq.report_exists'), 'existing_id' => $existing?->id], 409);
        }

        DB::table('audit_logs')->insert([
            'user_id'      => $user->id,
            'description'  => 'إنشاء التقرير الشهري ' . MF::reference($user->site_code, $ym) . ' مسودة',
            'is_automatic' => false,
            'at'           => now(),
        ]);

        return response()->json($this->payload(DB::table('monthly_reports')->find($id)), 201);
    }

    // GET /monthly-reports/{id}
    public function show(Request $request, int $id): JsonResponse
    {
        return response()->json($this->payload($this->mine($request, $id)));
    }
    // PUT /monthly-reports/{id} {manual, activities_summary, pending_issues, flag_reasons}: حفظ المسودة
    // الأرقام والأسباب تُرسل متداخلة: {"manual": {"drills": {"planned": 2}}}
    public function update(Request $request, int $id): JsonResponse
    {
        $row = $this->editable($request, $id);
        $data = $request->validate(MF::rules() + [
            'flag_reasons'     => ['nullable', 'array'],
            'flag_reasons.*.*' => ['nullable', 'string', 'max:2000'],
        ]);

        // {"drills": {"planned": 2}} ← {"drills.planned": 2}
        $manual = Arr::dot($data['manual'] ?? []);
        $reasons = array_filter(Arr::dot($data['flag_reasons'] ?? []), fn ($v) => trim((string) $v) !== '');

        DB::table('monthly_reports')->where('id', $row->id)->update(
            MF::manualColumns($manual) + [
                'activities_summary' => $data['activities_summary'] ?? null,
                'pending_issues'     => $data['pending_issues'] ?? null,
                'flag_reasons'       => json_encode($reasons, JSON_UNESCAPED_UNICODE),
                'updated_at'         => now(),
            ]
        );

        return response()->json($this->payload(DB::table('monthly_reports')->find($row->id)));
    }

    // GET /monthly-reports/{id}/weekly-activities: أنشطة الأسابيع المعتمدة لتعبئة الملخص (FR-60)
    public function weeklyActivities(Request $request, int $id): JsonResponse
    {
        $row = $this->mine($request, $id);
        $start = MF::monthStart($row->month);

        $weeks = DB::table('weekly_reports')
            ->where('site_code', $row->site_code)
            ->whereIn('stage', MF::WEEKLY_APPROVED)
            ->whereDate('period_to', '>=', $start->toDateString())
            ->whereDate('period_to', '<=', $start->endOfMonth()->toDateString())
            ->orderBy('period_from')
            ->get(['reference_no', 'activities']);

        $lines = [];
        foreach ($weeks as $w) {
            foreach (WeeklyFigures::fillActivities($w->activities) as $text) {
                foreach (preg_split('/\R/u', (string) $text) as $line) {
                    if (trim($line) !== '') {
                        $lines[] = '- ' . ltrim(trim($line), '-• ');
                    }
                }
            }
        }

        return response()->json([
            'weeks' => $weeks->pluck('reference_no'),
            'text'  => implode("\n", $lines),
        ]);
    }

    // POST /monthly-reports/{id}/submit {late_reason?}: الإرسال لمنسق HSEQ – الحقل (UC-36 خطوات 6 إلى 8)
    public function submit(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->editable($request, $id);
        $data = $request->validate(['late_reason' => ['nullable', 'string', 'max:2000']]);
        $user = $request->user();
        $f = $this->figures($row);

        // FR-62: أرقام غير صحيحة ← تُبيَّن الخانات (مسار 7أ)
        if ($f['errors']) {
            return response()->json([
                'message' => __('hseq.monthly_invalid'),
                'errors'  => $f['errors'],
            ], 422);
        }

        // FR-63: أرقام لافتة بلا سبب مكتوب (مسار 7ب)
        $reasons = json_decode((string) $row->flag_reasons, true) ?: [];
        $missing = array_values(array_filter(array_keys($f['flags']), fn ($k) => trim((string) ($reasons[$k] ?? '')) === ''));
        if ($missing) {
            return response()->json([
                'message' => __('hseq.monthly_flags'),
                'flags'   => $missing,
            ], 422);
        }

        // مسار 6أ: فات الموعد ← سبب التأخير
        $late = MF::isLate($row->month);
        $reason = trim((string) ($data['late_reason'] ?? ''));
        if ($late && $reason === '') {
            throw ValidationException::withMessages(['late_reason' => __('hseq.late_reason_required')]);
        }

        DB::transaction(function () use ($row, $user, $late, $reason, $f, $notifier) {
            DB::table('monthly_reports')->where('id', $row->id)->update([
                'stage'         => 'SiteReview',
                'weekly_sums'   => json_encode($f['weekly']),   // FR-59: تُثبَّت قيم الأسابيع
                'late_reason'   => $late ? $reason : null,
                'return_reason' => null,
                'updated_at'    => now(),
            ]);

            DB::table('stage_transitions')->insert([
                'subject_type' => 'monthly_report',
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
                'description'  => "إرسال التقرير الشهري {$row->reference_no} إلى مراجعة منسق HSEQ – الحقل",
                'is_automatic' => false,
                'at'           => now(),
            ]);

            $notifier->newMonthlyReport($row->id, (string) $row->reference_no, $row->site_code);
        });

        return response()->json($this->payload(DB::table('monthly_reports')->find($row->id)));
    }

    // ---------------------------------------------------------------

    /** الشهر المرسل YYYY-MM، ولا يُقبل شهر لم ينتهِ (شرط UC-36) */
    private function monthOf(Request $request): string
    {
        $data = $request->validate(['month' => ['required', 'date_format:Y-m']]);
        if (! MF::ended($data['month'])) {
            throw ValidationException::withMessages(['month' => __('hseq.month_not_ended')]);
        }

        return $data['month'];
    }

    private function find(string $site, string $ym): ?object
    {
        return DB::table('monthly_reports')->where('site_code', $site)->where('month', $ym)->first();
    }

    protected function mine(Request $request, int $id): object
    {
        $row = DB::table('monthly_reports')
            ->where('id', $id)
            ->where('site_code', $request->user()->site_code)
            ->first();
        abort_if(! $row, 404);

        return $row;
    }

    private function editable(Request $request, int $id): object
    {
        $row = $this->mine($request, $id);
        if ($row->stage !== 'Draft') {
            abort(response()->json(['message' => __('hseq.report_locked')], 422));
        }

        return $row;
    }

    /** returned ← late ← draft ← sent (كل تقرير في حالة واحدة) */
    private function status(object $r): string
    {
        if ($r->stage !== 'Draft') {
            return 'sent';
        }
        if (trim((string) $r->return_reason) !== '') {
            return 'returned';
        }

        return MF::isLate($r->month) ? 'late' : 'draft';
    }

    /** كل الأرقام: اليدوي + الأسبوعي (أو المثبّت) + البلاغات + المحسوب، والأخطاء والتنبيهات */
    private function figures(object $row): array
    {
        $manual = MF::manualValues($row);
        $weekly = $row->stage === 'Draft'
            ? MF::weeklySums($row->site_code, $row->month)
            : (json_decode((string) $row->weekly_sums, true) ?: MF::weeklySums($row->site_code, $row->month));
        [$cases, $brief] = MF::fromCases($row->site_code, $row->month);

        $values = $manual + $weekly + $cases;
        $values += MF::computed($values);

        // الشهر السابق للمقارنة (FR-63)
        $prevYm = MF::monthStart($row->month)->subMonth()->format('Y-m');
        $prev = $this->find($row->site_code, $prevYm);

        return [
            'manual' => $manual,
            'weekly' => $weekly,
            'values' => $values,
            'brief'  => $brief,
            'errors' => MF::errors($values),
            'flags'  => MF::flags($values, $prev ? MF::manualValues($prev) : null),
        ];
    }

    protected function payload(object $row): array
    {
        $f = $this->figures($row);

        return [
            'id'                 => $row->id,
            'reference_no'       => $row->reference_no,
            'site_code'          => $row->site_code,
            'month'              => $row->month,
            'due_date'           => MF::dueDate($row->month)->toDateString(),
            'is_late'            => $row->stage === 'Draft' && MF::isLate($row->month),
            'stage'              => $row->stage,
            'status'             => $this->status($row),
           'editable'           => $row->stage === 'Draft' && auth()->user()?->role === 'SiteReportsSpecialist',   // المنسق يطّلع فقط
            'late_reason'        => $row->late_reason,
            'return_reason'      => $row->return_reason,
            'activities_summary' => $row->activities_summary,
            'pending_issues'     => $row->pending_issues,
            'schema'             => MF::schema(),
            'values'             => $f['values'],     // «القسم.السطر» ← رقم أو null
            'errors'             => $f['errors'],     // FR-62 (تظهر أثناء التعبئة)
            'flags'              => $f['flags'],      // FR-63
            'flag_reasons'       => json_decode((string) $row->flag_reasons, true) ?: (object) [],
            'weeks'              => MF::weeks($row->site_code, $row->month),
            'brief'              => $f['brief'],      // حوادث الشهر (INC وNM)
        ];
    }
}