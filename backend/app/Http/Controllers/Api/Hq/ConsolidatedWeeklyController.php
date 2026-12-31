<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\ConsolidatedWeeklyFigures as CWF;
use App\Support\WeeklyFigures as WF;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * التقرير الأسبوعي المجمّع (MOG-HSEQ-Weekly) — UC-50، UC-38، UC-63، FR-69 إلى FR-75.
 *
 * GET    /hq/consolidated-weekly                 القائمة + الأسابيع المتاحة للإنشاء (FR-69)
 * POST   /hq/consolidated-weekly   {from}        إنشاء (أخصائي التقارير – الإدارة فقط، بعد نهاية الأسبوع، واحد للأسبوع) FR-70، FR-75
 * GET    /hq/consolidated-weekly/{id}            التقرير: الآلي (يتحدّث لين الاعتماد) + اليدوي
 * PUT    /hq/consolidated-weekly/{id}            حفظ الأقسام اليدوية 2، 10، 11، 13 (الأخصائي في «الإعداد») FR-73
 * POST   /hq/consolidated-weekly/{id}/submit     إرسال لمنسق الإدارة (+ سبب التأخير لو فات الموعد) UC-63
 * POST   /hq/consolidated-weekly/{id}/forward    المنسق ← المراقب ← المدير
 * POST   /hq/consolidated-weekly/{id}/approve    اعتماد المدير: تثبيت الأرقام ووقت الاعتماد (FR-74)
 * POST   /hq/consolidated-weekly/{id}/return     إرجاع للمرحلة السابقة بسبب مكتوب
 *
 * القسم 12 (أنشطة الجودة) يكتبه منسق الجودة من صفحة الجودة (UC-51) ← quality()
 */
class ConsolidatedWeeklyController extends Controller
{
    public const TYPE = 'consolidated_weekly';

    private const HOLDER = [
        'Preparation'     => 'HQReportsSpecialist',
        'HQConfirm'       => 'HQCoordinator',
        'MonitorApproval' => 'Monitor',
        'ManagerApproval' => 'DepartmentManager',
    ];

    private const NEXT = ['HQConfirm' => 'MonitorApproval', 'MonitorApproval' => 'ManagerApproval'];

    private const PREVIOUS = ['HQConfirm' => 'Preparation', 'MonitorApproval' => 'HQConfirm', 'ManagerApproval' => 'MonitorApproval'];

    private const MANUAL = ['audit_notes', 'tripoli_activities', 'benghazi_activities', 'environment'];

    // GET /hq/consolidated-weekly
    public function index(Request $request): JsonResponse
    {
        $rows = DB::table('consolidated_weeklies')->orderByDesc('period_from')->get();
        $closedPerWeek = DB::table('weekly_reports')->where('stage', 'Closed')
            ->selectRaw('period_from, COUNT(*) as n')->groupBy('period_from')->pluck('n', 'period_from');
        $total = DB::table('sites')->where('is_active', true)->count();

        $items = $rows->map(function ($r) use ($closedPerWeek, $total) {
            $from = substr((string) $r->period_from, 0, 10);
            $frozen = $r->stage === 'Closed' && $r->auto_sections
                ? count(json_decode($r->auto_sections, true)['included'] ?? []) : null;

            return [
                'id'           => $r->id,
                'reference_no' => $r->reference_no,
                'from'         => $from,
                'to'           => substr((string) $r->period_to, 0, 10),
                'week'         => WF::weekNumber(CarbonImmutable::parse($from, WF::TZ))[0],
                'stage'        => $r->stage,
                'sites_in'     => $frozen ?? (int) ($closedPerWeek[$from] ?? 0),
                'sites_total'  => $total,
                'approved_at'  => $r->approved_at,
                'is_late'      => $r->stage === 'Preparation' && CWF::isLate(CarbonImmutable::parse($from, WF::TZ)),
                'returned'     => (bool) $r->return_reason,
            ];
        });

        return response()->json([
            'items'      => $items,
            'can_create' => $request->user()->role === 'HQReportsSpecialist',
            'weeks'      => $this->creatableWeeks($rows->pluck('period_from')->map(fn ($d) => substr((string) $d, 0, 10))->all(), $closedPerWeek, $total),
        ]);
    }

    // POST /hq/consolidated-weekly {from}
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        abort_unless($user->role === 'HQReportsSpecialist', 403);
        $data = $request->validate(['from' => ['required', 'date_format:Y-m-d']]);
        $from = WF::weekStart(CarbonImmutable::parse($data['from'], WF::TZ));

        // UC-38 2أ: للأسبوع تقرير ← يفتحه كما هو
        $existing = DB::table('consolidated_weeklies')->where('period_from', $from->toDateString())->first();
        if ($existing) {
            return response()->json(['id' => $existing->id, 'existing' => true]);
        }
        // الأسبوع لازم يكون انتهى (FR-70)
        if (CarbonImmutable::now(WF::TZ)->lessThanOrEqualTo($from->addDays(6)->endOfDay())) {
            throw ValidationException::withMessages(['from' => __('hseq.cw_not_ended')]);
        }

        $ref = CWF::reference($from);
        $id = DB::transaction(function () use ($from, $ref, $user) {
            $id = DB::table('consolidated_weeklies')->insertGetId([
                'reference_no' => $ref,
                'created_by'   => $user->id,
                'period_from'  => $from->toDateString(),
                'period_to'    => $from->addDays(6)->toDateString(),
                'stage'        => 'Preparation',
                'created_at'   => now(),
                'updated_at'   => now(),
            ]);
            $this->transition($id, null, 'Preparation', $user->id, 'إنشاء التقرير');
            $this->audit($user->id, "إنشاء التقرير الأسبوعي المجمّع {$ref}");

            return $id;
        });
        // منسق الجودة يعرف إن القسم 12 يستناه
        app(CaseNotifier::class)->qualityNeeded($id, $ref);

        return response()->json(['id' => $id, 'existing' => false], 201);
    }

    // GET /hq/consolidated-weekly/{id}
    public function show(Request $request, int $id): JsonResponse
    {
        $r = $this->find($id);
        $from = CarbonImmutable::parse(substr((string) $r->period_from, 0, 10), WF::TZ);
        $role = $request->user()->role;

        // بعد الاعتماد: الأرقام المثبّتة (FR-74)، وقبله: تتحدّث مع كل تقرير حقل يُعتمد (FR-71)
        $auto = $r->stage === 'Closed' && $r->auto_sections
            ? json_decode($r->auto_sections, true)
            : CWF::build($from);

        $holder = self::HOLDER[$r->stage] ?? null;

        return response()->json([
            'id'           => $r->id,
            'reference_no' => $r->reference_no,
            'from'         => $auto['from'],
            'to'           => $auto['to'],
            'week'         => WF::weekNumber($from)[0],
            'stage'        => $r->stage,
            'return_reason' => $r->return_reason,
            'late_reason'  => $r->late_reason,
            'approved_at'  => $r->approved_at,
            'due_date'     => CWF::dueDate($from)->toDateString(),
            'is_late'      => CWF::isLate($from),
            'manual'       => [
                'audit_notes'         => (string) $r->audit_notes,
                'tripoli_activities'  => (string) $r->tripoli_activities,
                'benghazi_activities' => (string) $r->benghazi_activities,
                'quality_activities'  => (string) $r->quality_activities,
                'environment'         => (string) $r->environment,
            ],
            'auto'         => $auto,
            'holder'       => $holder,
            'mine'         => $holder === $role,
            'can_edit'     => $r->stage === 'Preparation' && $role === 'HQReportsSpecialist',
        ]);
    }

    // PUT /hq/consolidated-weekly/{id}
    public function update(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'Preparation');

        $rules = array_fill_keys(self::MANUAL, ['nullable', 'string', 'max:20000']);
        $data = $request->validate($rules);
        $row = [];
        foreach (self::MANUAL as $k) {
            if (array_key_exists($k, $data)) {
                $row[$k] = trim((string) $data[$k]) === '' ? null : $data[$k];
            }
        }
        DB::table('consolidated_weeklies')->where('id', $id)->update($row + ['updated_at' => now()]);

        return response()->json(['saved' => true]);
    }

    // POST /hq/consolidated-weekly/{id}/submit {late_reason?}
    public function submit(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'Preparation');
        $from = CarbonImmutable::parse(substr((string) $r->period_from, 0, 10), WF::TZ);

        // UC-63 4أ: فات الموعد ← سبب التأخير إلزامي
        $late = trim((string) $request->input('late_reason', ''));
        if (CWF::isLate($from) && $late === '' && ! $r->late_reason) {
            return response()->json(['message' => __('hseq.late_reason_required'), 'code' => 'late_reason_required'], 422);
        }

        DB::transaction(function () use ($r, $user, $late, $notifier) {
            DB::table('consolidated_weeklies')->where('id', $r->id)->update([
                'stage' => 'HQConfirm', 'return_reason' => null,
                'late_reason' => $late !== '' ? $late : $r->late_reason, 'updated_at' => now(),
            ]);
            $this->transition($r->id, 'Preparation', 'HQConfirm', $user->id, $late !== '' ? 'سبب التأخير: '.$late : null);
            $this->audit($user->id, "إرسال التقرير الأسبوعي المجمّع {$r->reference_no} لمنسق الإدارة");
            $notifier->hqForwarded((int) $r->id, (string) $r->reference_no, 'HQConfirm', self::TYPE);
        });

        return response()->json(['id' => $r->id, 'stage' => 'HQConfirm']);
    }

    // POST /hq/consolidated-weekly/{id}/forward
    public function forward(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        abort_unless(isset(self::NEXT[$r->stage]), 422, __('hseq.not_in_review'));
        $this->mustHold($user->role, $r, $r->stage);
        $to = self::NEXT[$r->stage];

        DB::transaction(function () use ($r, $to, $user, $notifier) {
            DB::table('consolidated_weeklies')->where('id', $r->id)->update(['stage' => $to, 'return_reason' => null, 'updated_at' => now()]);
            $this->transition($r->id, $r->stage, $to, $user->id);
            $this->audit($user->id, "إحالة التقرير {$r->reference_no} إلى «{$to}»");
            $notifier->hqForwarded((int) $r->id, (string) $r->reference_no, $to, self::TYPE);
        });

        return response()->json(['id' => $r->id, 'stage' => $to]);
    }

    // POST /hq/consolidated-weekly/{id}/approve — FR-74: تثبيت الأرقام ووقت الاعتماد
    public function approve(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'ManagerApproval');
        $from = CarbonImmutable::parse(substr((string) $r->period_from, 0, 10), WF::TZ);
        $auto = CWF::build($from);

        DB::transaction(function () use ($r, $user, $auto, $notifier) {
            DB::table('consolidated_weeklies')->where('id', $r->id)->update([
                'stage'         => 'Closed',
                'return_reason' => null,
                'auto_sections' => json_encode($auto, JSON_UNESCAPED_UNICODE),
                'approved_at'   => now(),
                'updated_at'    => now(),
            ]);
            // تقارير الحقول اللي دخلت فيه
            DB::table('weekly_reports')->where('period_from', $auto['from'])->where('stage', 'Closed')
                ->whereIn('site_code', collect($auto['included'])->pluck('code')->all() ?: ['-'])
                ->update(['consolidated_weekly_id' => $r->id]);
            $this->transition($r->id, 'ManagerApproval', 'Closed', $user->id, 'الاعتماد النهائي');
            $this->audit($user->id, "الاعتماد النهائي للتقرير الأسبوعي المجمّع {$r->reference_no}");
            $notifier->reportApproved(self::TYPE, (int) $r->id, (string) $r->reference_no, (int) $r->created_by);
        });

        return response()->json(['id' => $r->id, 'stage' => 'Closed']);
    }

    // POST /hq/consolidated-weekly/{id}/return {reason}
    public function sendBack(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        abort_unless(isset(self::PREVIOUS[$r->stage]), 422, __('hseq.not_in_review'));
        $this->mustHold($user->role, $r, $r->stage);

        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']], [
            'reason.required' => __('hseq.return_reason_required'),
        ]);
        $reason = trim($data['reason']);
        if ($reason === '') {
            throw ValidationException::withMessages(['reason' => __('hseq.return_reason_required')]);
        }
        $to = self::PREVIOUS[$r->stage];

        DB::transaction(function () use ($r, $to, $reason, $user, $notifier) {
            DB::table('consolidated_weeklies')->where('id', $r->id)->update(['stage' => $to, 'return_reason' => $reason, 'updated_at' => now()]);
            $this->transition($r->id, $r->stage, $to, $user->id, 'سبب الإرجاع: '.$reason);
            $this->audit($user->id, "إرجاع التقرير {$r->reference_no} إلى «{$to}»: {$reason}");
            $notifier->hqReturned((int) $r->id, (string) $r->reference_no, $to, '', null, $reason, self::TYPE);
        });

        return response()->json(['id' => $r->id, 'stage' => $to]);
    }

    // GET /hq/consolidated-weekly/{id}/path — مسار التقرير (نفس شكل /hq/threads/.../path)
    public function path(int $id): JsonResponse
    {
        $r = $this->find($id);
        $items = DB::table('stage_transitions as t')->leftJoin('users as u', 'u.id', '=', 't.user_id')
            ->where('t.subject_type', self::TYPE)->where('t.subject_id', $id)
            ->orderBy('t.at')->orderBy('t.id')
            ->get(['t.from_stage', 't.to_stage', 't.note', 't.at', 't.is_automatic', 'u.name', 'u.role'])
            ->map(fn ($x) => [
                'from_stage' => $x->from_stage, 'to_stage' => $x->to_stage, 'note' => $x->note, 'at' => $x->at,
                'user' => $x->name ? ['name' => $x->name, 'role' => $x->role] : null,
            ]);

        return response()->json(['stage' => $r->stage, 'holder_role' => self::HOLDER[$r->stage] ?? null, 'items' => $items]);
    }

    // POST /hq/consolidated-weekly/{id}/remind-quality — الأخصائي يذكّر منسق الجودة (القسم 12 فاضي)
    public function remindQuality(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'Preparation');
        $notifier->qualityNeeded((int) $r->id, (string) $r->reference_no, true);
        $this->audit($user->id, "تذكير منسق الجودة بأنشطة الجودة في {$r->reference_no}");

        return response()->json(['sent' => true]);
    }

    // GET /quality/consolidated-weekly/current — أقدم تقرير مجمّع ما اعتُمدش (للنافذة اللي تطلع لمنسق الجودة)
    public function qualityCurrent(): JsonResponse
    {
        $r = DB::table('consolidated_weeklies')->where('stage', '!=', 'Closed')->orderBy('period_from')->first();

        return $this->qualityPayload($r);
    }

    // GET /quality/consolidated-weekly/{id} — تقرير معيّن (من الإشعار)
    public function qualityShow(int $id): JsonResponse
    {
        return $this->qualityPayload(DB::table('consolidated_weeklies')->where('id', $id)->first());
    }
    public function quality(Request $request, int $id): JsonResponse
    {
        $r = $this->find($id);
        abort_if($r->stage === 'Closed', 422, __('hseq.not_in_review'));
        $data = $request->validate(['quality_activities' => ['nullable', 'string', 'max:20000']]);
        $text = trim((string) ($data['quality_activities'] ?? ''));
        DB::table('consolidated_weeklies')->where('id', $id)->update(['quality_activities' => $text === '' ? null : $text, 'updated_at' => now()]);
        $this->audit($request->user()->id, "تحديث أنشطة الجودة (القسم 12) في {$r->reference_no}");

        // كتب نص جديد ← نبلّغوا الأخصائي اللي أنشأ التقرير باش يكمّل
        if ($text !== '' && $text !== trim((string) $r->quality_activities)) {
            app(CaseNotifier::class)->qualityWritten((int) $r->id, (string) $r->reference_no, (int) $r->created_by);
        }

        return response()->json(['saved' => true]);
    }

    // ---------------------------------------------------------------

    /** الأسابيع اللي انتهت وما عندهاش تقرير مجمّع (آخر 8 أسابيع) */
    private function creatableWeeks(array $taken, $closedPerWeek, int $total): array
    {
        $out = [];
        $week = WF::weekStart(CarbonImmutable::now(WF::TZ))->subDays(7); // آخر أسبوع انتهى
        for ($i = 0; $i < 8; $i++, $week = $week->subDays(7)) {
            $d = $week->toDateString();
            if (in_array($d, $taken, true)) {
                continue;
            }
            $out[] = [
                'from'     => $d,
                'to'       => $week->addDays(6)->toDateString(),
                'week'     => WF::weekNumber($week)[0],
                'sites_in' => (int) ($closedPerWeek[$d] ?? 0),
                'sites_total' => $total,
            ];
        }

        return $out;
    }

    private function qualityPayload(?object $r): JsonResponse
    {
        if (! $r) {
            return response()->json(['report' => null]);
        }
        $from = CarbonImmutable::parse(substr((string) $r->period_from, 0, 10), WF::TZ);

        return response()->json(['report' => [
            'id'                 => $r->id,
            'reference_no'       => $r->reference_no,
            'from'               => $from->toDateString(),
            'to'                 => $from->addDays(6)->toDateString(),
            'week'               => WF::weekNumber($from)[0],
            'stage'              => $r->stage,
            'can_edit'           => $r->stage !== 'Closed',
            'quality_activities' => (string) $r->quality_activities,
            'nonconformities'    => CWF::build($from)['nonconformities'],
        ]]);
    }

    private function find(int $id): object
    {
        $r = DB::table('consolidated_weeklies')->where('id', $id)->first();
        abort_if(! $r, 404);

        return $r;
    }

    private function mustHold(string $role, object $r, string $stage): void
    {
        if ($r->stage !== $stage || (self::HOLDER[$stage] ?? null) !== $role) {
            abort(response()->json(['message' => __('hseq.not_in_review')], 422));
        }
    }

    private function transition(int $id, ?string $from, string $to, int $userId, ?string $note = null): void
    {
        DB::table('stage_transitions')->insert([
            'subject_type' => self::TYPE,
            'subject_id'   => $id,
            'from_stage'   => $from,
            'to_stage'     => $to,
            'user_id'      => $userId,
            'note'         => $note,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }

    private function audit(int $userId, string $text): void
    {
        DB::table('audit_logs')->insert([
            'user_id'      => $userId,
            'description'  => $text,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }
}