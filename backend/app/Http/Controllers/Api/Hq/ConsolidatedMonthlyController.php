<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\ConsolidatedMonthlyFigures as CMF;
use App\Support\MonthlyFigures as MF;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * التقرير الشهري المجمّع (HSEQ-MR) — UC-50، UC-38، UC-63، FR-69 إلى FR-75.
 *
 * GET    /hq/consolidated-monthly                 القائمة + الأشهر المتاحة للإنشاء
 * POST   /hq/consolidated-monthly   {month}       إنشاء (الأخصائي، بعد نهاية الشهر، واحد للشهر)؛ القسم 1 يتعبّى من تقارير الحقول
 * GET    /hq/consolidated-monthly/{id}            التقرير
 * PUT    /hq/consolidated-monthly/{id}            حفظ القسم 1 (أنشطة كل حقل) — الأخصائي في «الإعداد»
 * POST   /hq/consolidated-monthly/{id}/submit|forward|approve|return
 * GET    /hq/consolidated-monthly/{id}/path
 *
 * الموعد: يوم 10 من الشهر التالي (A-12). بعد الاعتماد الأقسام 2–4 تتثبّت (FR-74).
 */
class ConsolidatedMonthlyController extends Controller
{
    public const TYPE = 'consolidated_monthly';

    private const HOLDER = [
        'Preparation'     => 'HQReportsSpecialist',
        'HQConfirm'       => 'HQCoordinator',
        'MonitorApproval' => 'Monitor',
        'ManagerApproval' => 'DepartmentManager',
    ];

    private const NEXT = ['HQConfirm' => 'MonitorApproval', 'MonitorApproval' => 'ManagerApproval'];

    private const PREVIOUS = ['HQConfirm' => 'Preparation', 'MonitorApproval' => 'HQConfirm', 'ManagerApproval' => 'MonitorApproval'];

    // GET /hq/consolidated-monthly
    public function index(Request $request): JsonResponse
    {
        $rows = DB::table('consolidated_monthlies')->orderByDesc('month')->get();
        $closedPerMonth = DB::table('monthly_reports')->where('stage', 'Closed')
            ->selectRaw('month, COUNT(*) as n')->groupBy('month')->pluck('n', 'month');
        $total = DB::table('sites')->where('is_active', true)->count();

        $items = $rows->map(fn ($r) => [
            'id'           => $r->id,
            'reference_no' => $r->reference_no,
            'month'        => $r->month,
            'stage'        => $r->stage,
            'sites_in'     => $r->stage === 'Closed' && $r->auto_sections
                ? count(json_decode($r->auto_sections, true)['included'] ?? [])
                : (int) ($closedPerMonth[$r->month] ?? 0),
            'sites_total'  => $total,
            'approved_at'  => $r->approved_at,
            'is_late'      => $r->stage !== 'Closed' && CMF::isLate($r->month),
            'returned'     => (bool) $r->return_reason,
        ]);

        // الأشهر المنتهية (آخر 6) اللي ما عندهاش تقرير مجمّع
        $taken = $rows->pluck('month')->all();
        $months = [];
        $m = CarbonImmutable::now(MF::TZ)->startOfMonth()->subMonth();
        for ($i = 0; $i < 6; $i++, $m = $m->subMonth()) {
            $ym = $m->format('Y-m');
            if (! in_array($ym, $taken, true)) {
                $months[] = ['month' => $ym, 'sites_in' => (int) ($closedPerMonth[$ym] ?? 0), 'sites_total' => $total];
            }
        }

        return response()->json([
            'items'      => $items,
            'can_create' => $request->user()->role === 'HQReportsSpecialist',
            'months'     => $months,
        ]);
    }

    // POST /hq/consolidated-monthly {month}
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        abort_unless($user->role === 'HQReportsSpecialist', 403);
        $ym = $request->validate(['month' => ['required', 'date_format:Y-m']])['month'];

        $existing = DB::table('consolidated_monthlies')->where('month', $ym)->first();
        if ($existing) {
            return response()->json(['id' => $existing->id, 'existing' => true]);
        }
        if (CarbonImmutable::now(MF::TZ)->lessThanOrEqualTo(MF::monthStart($ym)->endOfMonth())) {
            throw ValidationException::withMessages(['month' => __('hseq.cm_not_ended')]);
        }

        $ref = CMF::reference($ym);
        $id = DB::transaction(function () use ($ym, $ref, $user) {
            $id = DB::table('consolidated_monthlies')->insertGetId([
                'reference_no'     => $ref,
                'created_by'       => $user->id,
                'month'            => $ym,
                // القسم 1 أوّليًا من ملخص أنشطة تقارير الحقول المعتمدة، والأخصائي يصيغه
                'field_activities' => json_encode(CMF::draftActivities($ym), JSON_UNESCAPED_UNICODE),
                'stage'            => 'Preparation',
                'created_at'       => now(),
                'updated_at'       => now(),
            ]);
            $this->transition($id, null, 'Preparation', $user->id, 'إنشاء التقرير');
            $this->audit($user->id, "إنشاء التقرير الشهري المجمّع {$ref}");

            return $id;
        });

        return response()->json(['id' => $id, 'existing' => false], 201);
    }

    // GET /hq/consolidated-monthly/{id}
    public function show(Request $request, int $id): JsonResponse
    {
        $r = $this->find($id);
        $role = $request->user()->role;
        $auto = $r->stage === 'Closed' && $r->auto_sections ? json_decode($r->auto_sections, true) : CMF::build($r->month);
        $holder = self::HOLDER[$r->stage] ?? null;
        $saved = json_decode((string) $r->field_activities, true) ?: [];

        return response()->json([
            'id'            => $r->id,
            'reference_no'  => $r->reference_no,
            'month'         => $r->month,
            'stage'         => $r->stage,
            'return_reason' => $r->return_reason,
            'late_reason'   => $r->late_reason,
            'approved_at'   => $r->approved_at,
            'due_date'      => CMF::dueDate($r->month),
            'is_late'       => CMF::isLate($r->month),
            'areas'         => collect(CMF::AREAS)->map(fn ($area, $code) => [
                'code' => $code, 'area' => $area, 'text' => (string) ($saved[$code] ?? ''),
            ])->values(),
            // ملخص تقرير الحقل (لو اعتُمد بعد الإنشاء، الأخصائي ينسخه بزر)
            'drafts'        => $r->stage === 'Preparation' ? CMF::draftActivities($r->month) : (object) [],
            'auto'          => $auto,
            'holder'        => $holder,
            'mine'          => $holder === $role,
            'can_edit'      => $r->stage === 'Preparation' && $role === 'HQReportsSpecialist',
        ]);
    }

    // PUT /hq/consolidated-monthly/{id} {activities: {MCX: "...", ...}}
    public function update(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'Preparation');
        $data = $request->validate(['activities' => ['array'], 'activities.*' => ['nullable', 'string', 'max:20000']]);

        $clean = [];
        foreach (CMF::AREAS as $code => $_) {
            $clean[$code] = trim((string) ($data['activities'][$code] ?? ''));
        }
        DB::table('consolidated_monthlies')->where('id', $id)->update([
            'field_activities' => json_encode($clean, JSON_UNESCAPED_UNICODE), 'updated_at' => now(),
        ]);

        return response()->json(['saved' => true]);
    }

    // POST /hq/consolidated-monthly/{id}/submit {late_reason?}
    public function submit(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'Preparation');

        $late = trim((string) $request->input('late_reason', ''));
        if (CMF::isLate($r->month) && $late === '' && ! $r->late_reason) {
            return response()->json(['message' => __('hseq.late_reason_required'), 'code' => 'late_reason_required'], 422);
        }

        DB::transaction(function () use ($r, $user, $late, $notifier) {
            DB::table('consolidated_monthlies')->where('id', $r->id)->update([
                'stage' => 'HQConfirm', 'return_reason' => null,
                'late_reason' => $late !== '' ? $late : $r->late_reason, 'updated_at' => now(),
            ]);
            $this->transition($r->id, 'Preparation', 'HQConfirm', $user->id, $late !== '' ? 'سبب التأخير: '.$late : null);
            $this->audit($user->id, "إرسال التقرير الشهري المجمّع {$r->reference_no} لمنسق الإدارة");
            $notifier->hqForwarded((int) $r->id, (string) $r->reference_no, 'HQConfirm', self::TYPE);
        });

        return response()->json(['id' => $r->id, 'stage' => 'HQConfirm']);
    }

    // POST /hq/consolidated-monthly/{id}/forward
    public function forward(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        abort_unless(isset(self::NEXT[$r->stage]), 422, __('hseq.not_in_review'));
        $this->mustHold($user->role, $r, $r->stage);
        $to = self::NEXT[$r->stage];

        DB::transaction(function () use ($r, $to, $user, $notifier) {
            DB::table('consolidated_monthlies')->where('id', $r->id)->update(['stage' => $to, 'return_reason' => null, 'updated_at' => now()]);
            $this->transition($r->id, $r->stage, $to, $user->id);
            $this->audit($user->id, "إحالة التقرير {$r->reference_no} إلى «{$to}»");
            $notifier->hqForwarded((int) $r->id, (string) $r->reference_no, $to, self::TYPE);
        });

        return response()->json(['id' => $r->id, 'stage' => $to]);
    }

    // POST /hq/consolidated-monthly/{id}/approve — FR-74
    public function approve(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->find($id);
        $this->mustHold($user->role, $r, 'ManagerApproval');
        $auto = CMF::build($r->month);

        DB::transaction(function () use ($r, $user, $auto, $notifier) {
            DB::table('consolidated_monthlies')->where('id', $r->id)->update([
                'stage' => 'Closed', 'return_reason' => null,
                'auto_sections' => json_encode($auto, JSON_UNESCAPED_UNICODE),
                'approved_at' => now(), 'updated_at' => now(),
            ]);
            DB::table('monthly_reports')->where('month', $r->month)->where('stage', 'Closed')
                ->whereIn('site_code', collect($auto['included'])->pluck('code')->all() ?: ['-'])
                ->update(['consolidated_monthly_id' => $r->id]);
            $this->transition($r->id, 'ManagerApproval', 'Closed', $user->id, 'الاعتماد النهائي');
            $this->audit($user->id, "الاعتماد النهائي للتقرير الشهري المجمّع {$r->reference_no}");
            $notifier->reportApproved(self::TYPE, (int) $r->id, (string) $r->reference_no, (int) $r->created_by);
        });

        return response()->json(['id' => $r->id, 'stage' => 'Closed']);
    }

    // POST /hq/consolidated-monthly/{id}/return {reason}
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
            DB::table('consolidated_monthlies')->where('id', $r->id)->update(['stage' => $to, 'return_reason' => $reason, 'updated_at' => now()]);
            $this->transition($r->id, $r->stage, $to, $user->id, 'سبب الإرجاع: '.$reason);
            $this->audit($user->id, "إرجاع التقرير {$r->reference_no} إلى «{$to}»: {$reason}");
            $notifier->hqReturned((int) $r->id, (string) $r->reference_no, $to, '', null, $reason, self::TYPE);
        });

        return response()->json(['id' => $r->id, 'stage' => $to]);
    }

    // GET /hq/consolidated-monthly/{id}/path
    public function path(int $id): JsonResponse
    {
        $r = $this->find($id);
        $items = DB::table('stage_transitions as t')->leftJoin('users as u', 'u.id', '=', 't.user_id')
            ->where('t.subject_type', self::TYPE)->where('t.subject_id', $id)
            ->orderBy('t.at')->orderBy('t.id')
            ->get(['t.from_stage', 't.to_stage', 't.note', 't.at', 'u.name', 'u.role'])
            ->map(fn ($x) => [
                'from_stage' => $x->from_stage, 'to_stage' => $x->to_stage, 'note' => $x->note, 'at' => $x->at,
                'user' => $x->name ? ['name' => $x->name, 'role' => $x->role] : null,
            ]);

        return response()->json(['stage' => $r->stage, 'holder_role' => self::HOLDER[$r->stage] ?? null, 'items' => $items]);
    }

    // ---------------------------------------------------------------

    private function find(int $id): object
    {
        $r = DB::table('consolidated_monthlies')->where('id', $id)->first();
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
            'subject_type' => self::TYPE, 'subject_id' => $id, 'from_stage' => $from, 'to_stage' => $to,
            'user_id' => $userId, 'note' => $note, 'is_automatic' => false, 'at' => now(),
        ]);
    }

    private function audit(int $userId, string $text): void
    {
        DB::table('audit_logs')->insert(['user_id' => $userId, 'description' => $text, 'is_automatic' => false, 'at' => now()]);
    }
}