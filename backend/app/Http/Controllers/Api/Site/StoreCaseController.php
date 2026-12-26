<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreCaseRequest;
use App\Services\CaseNotifier;
use App\Support\RiskLevel;
use App\Support\TableRow;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Throwable;

class StoreCaseController extends Controller
{
    public function __invoke(StoreCaseRequest $request, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();

        // FR-24: نفس البلاغ أُرسل مرتين
        if ($existing = $this->findExisting($request->input('client_id'), $user->id)) {
            return $existing;
        }

        $data = $request->validated();
        $stored = [];

        try {
            $case = DB::transaction(fn () => $this->store($request, $data, $user, $notifier, $stored));
        } catch (UniqueConstraintViolationException $e) {
            $this->removeFiles($stored);
            // وصل طلبان بنفس client_id في اللحظة نفسها
            if ($existing = $this->findExisting($data['client_id'], $user->id)) {
                return $existing;
            }
            throw $e;
        } catch (Throwable $e) {
            $this->removeFiles($stored);
            throw $e;
        }

        return response()->json($this->payload($case), 201);
    }

    private function findExisting(string $clientId, int $userId): ?JsonResponse
    {
        $case = DB::table('cases')->where('client_id', $clientId)->first();
        if (! $case) {
            return null;
        }
        if ((int) $case->created_by !== $userId) {
            return response()->json(['message' => __('hseq.duplicate_client')], 422);
        }

        return response()->json($this->payload($case), 200);
    }

    private function store(StoreCaseRequest $request, array $data, $user, CaseNotifier $notifier, array &$stored): object
    {
        $site = $user->site_code;
        $type = $data['case_type_code'];
        $ref = $this->nextReference($site, $type);
        $actions = $data['actions'] ?? [];

        $caseId = DB::table('cases')->insertGetId(TableRow::make('cases', [
            'reference_no'            => $ref,
            'client_id'               => $data['client_id'],
            'site_code'               => $site,
            'case_type_code'          => $type,
            'golden_rule_id'          => $data['golden_rule_id'] ?? null,   // اختيارية
            'concerned_department_id' => $data['concerned_department_id'],
            'event_department_id'     => $data['event_department_id'],      // DEPT
            'created_by'              => $user->id,
            'title'                   => $data['title'],
            'description'             => $data['description'] ?? null,
            'domain'                  => $data['domain'],
            'event_date'              => $data['event_date'],
            'event_time'              => $data['event_time'],
            'event_site'              => trim($data['event_site']),
            'location'                => $data['location'],
            // أسماء الأعمدة في الجدول latitude / longitude
            'latitude'                => $data['lat'],
            'longitude'               => $data['lng'],
            'equipment'               => $data['equipment'],
            'activity'                => $data['activity'],
            'contractor_name'         => $data['contractor_name'],
            'potential_outcome'       => $data['potential_outcome'] ?? null,
            'immediate_action'        => $data['immediate_action'] ?? null,
            'likelihood'              => $data['likelihood'],
            'severity'                => $data['severity'],
            'stage'                   => 'SiteReview',
            'requires_actions'        => count($actions) > 0,
            'is_imported'             => false,
            'is_archived'             => false,
        ]));

        // تفاصيل الحادث (INC فقط)
        $inc = null;
        if ($type === 'INC') {
                        $inc = self::cleanIncidentData($data['incident']);
            DB::table('incident_details')->insert(TableRow::make('incident_details', ['case_id' => $caseId] + $inc));
        }

        // الصور
        foreach ($request->file('photos', []) as $photo) {
            $path = $photo->store("cases/{$caseId}", 'public');
            $stored[] = $path;
            DB::table('case_photos')->insert(TableRow::make('case_photos', [
                'case_id'     => $caseId,
                'path'        => $path,
                'attached_at' => now(),
            ]));
        }

        // الإجراءات المقترحة (UC-46)
        foreach ($actions as $a) {
            DB::table('case_actions')->insert(TableRow::make('case_actions', [
                'case_id'       => $caseId,
                'department_id' => $a['department_id'],
                'description'   => $a['description'],
                'type'          => $a['type'],
                'due_date'      => $a['due_date'],
            ]));
        }

        // الإشعارات
        $notifier->newCase($caseId, $ref, $site);
        if ($inc && $this->isUrgent($inc)) {
            $notifier->urgent($caseId, $ref, $site, $inc['grade_or_class']);
        }

        // UC-45 خطوة 10: مسار البلاغ وسجل التدقيق
        DB::table('stage_transitions')->insert([
            'subject_type' => 'case',
            'subject_id'   => $caseId,
            'from_stage'   => null,          // المسودة كانت على الهاتف فقط
            'to_stage'     => 'SiteReview',
            'user_id'      => $user->id,
            'note'         => null,
            'is_automatic' => false,
            'at'           => now(),
        ]);

        DB::table('audit_logs')->insert([
            'user_id'      => $user->id,
            'description'  => "إرسال البلاغ {$ref} إلى مراجعة منسق الموقع",
            'is_automatic' => false,
            'at'           => now(),
        ]);

        return DB::table('cases')->where('id', $caseId)->first();
    }

    // FR-19: الموقع-النوع-تسلسل من 4 أرقام، يُعطى عند الإرسال فقط
    private function nextReference(string $site, string $type): string
    {
        $prefix = "{$site}-{$type}-";
        $last = DB::table('cases')
            ->where('reference_no', 'like', $prefix . '%')
            ->lockForUpdate()
            ->orderByDesc('reference_no')
            ->value('reference_no');
        $next = $last ? ((int) substr($last, strlen($prefix))) + 1 : 1;

        return $prefix . str_pad((string) $next, 4, '0', STR_PAD_LEFT);
    }

    // LTI أو FAT، ووفاة المرض المهني تُعدّ FAT
    private function isUrgent(array $inc): bool
    {
        return ($inc['harm_type'] === 'Injury' && in_array($inc['grade_or_class'], config('hseq_lists.urgent_grades'), true))
            || ($inc['harm_type'] === 'OccupationalIllness' && $inc['grade_or_class'] === 'Fatality');
    }

    // يفرّغ الحقول غير المنطبقة حتى لا تُحفظ قيم متضاربة
    public static function cleanIncidentData(array $i): array    {
        $type = $i['incident_type'];
        $harmed = in_array($i['harm_type'], ['Injury', 'OccupationalIllness'], true);
        $shutdown = $i['caused_shutdown'] === true;

        return [
            'incident_type'     => $type,
            'estimated_qty_bbl' => $type === 'Oil leak' ? $i['estimated_qty_bbl'] : null,
            'spilled_material'  => $type === 'Environmental incident' ? $i['spilled_material'] : null,
            'gas_qty_mmscf'     => $type === 'Gas leak' ? $i['gas_qty_mmscf'] : null,
            'harm_type'         => $i['harm_type'],
            'injured_category'  => $harmed ? $i['injured_category'] : null,
            'grade_or_class'    => $harmed ? $i['grade_or_class'] : null,
            'injury_kind'       => $harmed ? $i['injury_kind'] : null,
            'lost_days'         => $harmed ? ($i['lost_days'] ?? null) : null,
            'caused_shutdown'   => $shutdown,
            'shutdown_type'     => $shutdown ? $i['shutdown_type'] : null,
            'shutdown_hours'    => $shutdown ? $i['shutdown_hours'] : null,
            'function'          => $i['function'],
            'immediate_cause'   => $i['immediate_cause'],
            'cause_explanation' => $i['cause_explanation'] ?? null,
        ];
    }

    // يحذف الصور المحفوظة إذا فشل حفظ البلاغ
    private function removeFiles(array $paths): void
    {
        if ($paths) {
            Storage::disk('public')->delete($paths);
        }
    }

    private function payload(object $case): array
    {
        $score = RiskLevel::score($case->likelihood, $case->severity);

        return [
            'id'           => $case->id,
            'client_id'    => $case->client_id,
            'reference_no' => $case->reference_no,
            'stage'        => $case->stage,
            'risk_score'   => $score,
            'risk_level'   => RiskLevel::level($score),
            'created_at'   => $case->created_at ?? null,
        ];
    }
}