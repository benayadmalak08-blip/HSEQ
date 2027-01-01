<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\QualityFlow;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

/**
 * وحدة الجودة لمنسق HSEQ – الحقل (تطبيق الهاتف):
 * UC-19 تسجيل تدقيق، UC-31 تسجيل حالة عدم مطابقة، UC-32 العرض والبحث،
 * UC-55 التفاصيل، UC-30 إقفال إجراء الحالة بصورة إثبات،
 * وتصحيح العنصر المُرجَع من منسق الجودة وإعادة إرساله (FR-108).
 */
class QualityController extends Controller
{
    // GET /quality/audits?q=&type=Internal|External&stage=&page=
    // UC-32: تدقيقات الحقل، ومع كل تدقيق حالاته بأرقامها ومراحلها (FR-106)
    public function index(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;
        $q = trim((string) $request->query('q', ''));
        $type = $request->query('type');
        $stage = $request->query('stage');
        $discipline = $request->query('discipline');

        $audits = DB::table('audits as a')
            ->where('a.site_code', $site)
            ->when(in_array($type, ['Internal', 'External'], true), fn ($w) => $w->where('a.type', $type))
            ->when($discipline, fn ($w) => $w->where('a.discipline', $discipline))
            // المرحلة: للتدقيق نفسه أو لإحدى حالاته
            ->when($stage, fn ($w) => $w->where(fn ($x) => $x
                ->where('a.stage', $stage)
                ->orWhereExists(fn ($e) => $e->selectRaw('1')->from('nonconformities as n')
                    ->whereColumn('n.audit_id', 'a.id')->where('n.stage', $stage))))
            // البحث برقم التدقيق أو الحالة أو العنوان
            ->when($q !== '', fn ($w) => $w->where(fn ($x) => $x
                ->where('a.reference_no', 'like', "%{$q}%")
                ->orWhere('a.topic', 'like', "%{$q}%")
                ->orWhereExists(fn ($e) => $e->selectRaw('1')->from('nonconformities as n')
                    ->whereColumn('n.audit_id', 'a.id')
                    ->where(fn ($y) => $y->where('n.reference_no', 'like', "%{$q}%")
                        ->orWhere('n.title', 'like', "%{$q}%")))))
            ->orderByDesc('a.id')
            ->paginate(20, ['a.id', 'a.reference_no', 'a.type', 'a.discipline', 'a.auditee', 'a.topic', 'a.audit_date', 'a.stage', 'a.return_reason', 'a.created_at']);

        $ids = collect($page = $audits->items())->pluck('id');
        $ncrs = DB::table('nonconformities')
            ->whereIn('audit_id', $ids)
            ->orderBy('id')
            ->get(['id', 'audit_id', 'reference_no', 'title', 'classification', 'stage', 'due_date', 'return_reason'])
            ->groupBy('audit_id');

        $items = collect($page)->map(fn ($a) => $this->auditRow($a) + [
            'nonconformities' => ($ncrs[$a->id] ?? collect())->map(fn ($n) => $this->ncrRow($n))->values(),
        ]);

        return response()->json([
            'items'     => $items,
            'next_page' => $audits->hasMorePages() ? $audits->currentPage() + 1 : null,
            'counts'    => $this->counts($site),
        ]);
    }

    // POST /quality/audits — UC-19: تسجيل تدقيق وإرساله لمنسق الجودة (FR-103، FR-104)
    public function storeAudit(Request $request, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $data = $this->validateAudit($request);

        $id = DB::transaction(function () use ($user, $data, $notifier) {
            $ref = QualityFlow::nextReference('audits', $user->site_code, 'AUD');
            $id = DB::table('audits')->insertGetId($data + [
                'reference_no' => $ref,
                'site_code'    => $user->site_code,
                'created_by'   => $user->id,
                'stage'        => 'QualityReview',
                'created_at'   => now(),
                'updated_at'   => now(),
            ]);
            QualityFlow::transition('audit', $id, null, 'QualityReview', $user->id);
            QualityFlow::log($user->id, "تسجيل التدقيق {$ref} وإرساله لمنسق الجودة");
            $notifier->qualitySubmitted('audit', $id, $ref, $user->site_code);

            return $id;
        });

        return response()->json($this->auditDetail($this->audit($request, $id)), 201);
    }

    // GET /quality/audits/{id} — UC-55: التدقيق وحالاته
    public function showAudit(Request $request, int $id): JsonResponse
    {
        return response()->json($this->auditDetail($this->audit($request, $id)));
    }

    // PUT /quality/audits/{id} — تصحيح التدقيق المُرجَع وإعادة إرساله لمنسق الجودة
    public function resubmitAudit(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $audit = $this->audit($request, $id);
        if ($audit->stage !== 'SiteCoordinator') {
            return response()->json(['message' => __('hseq.quality_not_returned')], 422);
        }
        $data = $this->validateAudit($request);

        DB::transaction(function () use ($audit, $data, $user, $notifier) {
            DB::table('audits')->where('id', $audit->id)->update($data + [
                'stage'         => 'QualityReview',
                'return_reason' => null,
                'updated_at'    => now(),
            ]);
            QualityFlow::transition('audit', $audit->id, 'SiteCoordinator', 'QualityReview', $user->id);
            QualityFlow::log($user->id, "تصحيح التدقيق المُرجَع {$audit->reference_no} وإعادة إرساله لمنسق الجودة");
            $notifier->qualitySubmitted('audit', $audit->id, $audit->reference_no, $audit->site_code, true);
        });

        return response()->json($this->auditDetail($this->audit($request, $id)));
    }

    // POST /quality/audits/{id}/nonconformities — UC-31 (FR-104، FR-105)
    public function storeNcr(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $audit = $this->audit($request, $id);
        if ($audit->stage === 'Closed') {
            return response()->json(['message' => __('hseq.audit_closed')], 422);
        }
        $data = $this->canonical($audit->site_code, $this->validateNcr($request));

        $ncrId = DB::transaction(function () use ($audit, $data, $user, $notifier) {
            $ref = QualityFlow::nextReference('nonconformities', $audit->site_code, 'NCR');
            $ncrId = DB::table('nonconformities')->insertGetId($data + [
                'reference_no' => $ref,
                'audit_id'     => $audit->id,
                'created_by'   => $user->id,
                'stage'        => 'QualityReview',
                'created_at'   => now(),
                'updated_at'   => now(),
            ]);
            QualityFlow::transition('nonconformity', $ncrId, null, 'QualityReview', $user->id);
            QualityFlow::openChat($ncrId);
           QualityFlow::systemMessage($ncrId, 'QualityReview', "سُجّلت الحالة {$ref} وأُرسلت لمنسق الجودة للمراجعة.", $user->id);
            QualityFlow::log($user->id, "تسجيل حالة عدم المطابقة {$ref} من التدقيق {$audit->reference_no} وإرسالها لمنسق الجودة");
            $notifier->qualitySubmitted('nonconformity', $ncrId, $ref, $audit->site_code);

            return $ncrId;
        });

        return response()->json($this->ncrDetail($this->ncr($request, $ncrId)), 201);
    }

    // GET /quality/nonconformities/{id} — UC-55: الحالة والتدقيق الذي ظهرت فيه
    public function showNcr(Request $request, int $id): JsonResponse
    {
        return response()->json($this->ncrDetail($this->ncr($request, $id)));
    }

    // GET /quality/suggestions — اقتراحات «الموقع» و«رقم المعدة» من حالات نفس الحقل
    // الأكثر استعمالًا أول، وبدون تكرار حتى لو اختلفت الحروف الكبيرة والصغيرة
    public function suggestions(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;

        return response()->json([
            'locations' => $this->distinctValues($site, 'location'),
            'equipment' => $this->distinctValues($site, 'equipment_tag'),
        ]);
    }

    // PUT /quality/nonconformities/{id} — تصحيح الحالة المُرجَعة وإعادة إرسالها لمنسق الجودة
    public function resubmitNcr(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $ncr = $this->ncr($request, $id);
        if ($ncr->stage !== 'SiteCoordinator') {
            return response()->json(['message' => __('hseq.quality_not_returned')], 422);
        }
        $data = $this->canonical($ncr->site_code, $this->validateNcr($request));

        DB::transaction(function () use ($ncr, $data, $user, $notifier) {
            DB::table('nonconformities')->where('id', $ncr->id)->update($data + [
                'stage'         => 'QualityReview',
                'return_reason' => null,
                'updated_at'    => now(),
            ]);
            QualityFlow::transition('nonconformity', $ncr->id, 'SiteCoordinator', 'QualityReview', $user->id);
           QualityFlow::systemMessage($ncr->id, 'QualityReview', "صُحّحت الحالة {$ncr->reference_no} وأُعيد إرسالها لمنسق الجودة.", $user->id);  
            QualityFlow::log($user->id, "تصحيح حالة عدم المطابقة المُرجَعة {$ncr->reference_no} وإعادة إرسالها لمنسق الجودة");
            $notifier->qualitySubmitted('nonconformity', $ncr->id, $ncr->reference_no, $ncr->site_code, true);
        });

        return response()->json($this->ncrDetail($this->ncr($request, $id)));
    }

    // POST /quality/nonconformities/{id}/close {what_was_done, photo, late_reason?}
    // UC-30 / FR-110: إقفال الإجراء بعد الاعتماد فقط، بصورة إثبات إلزامية
    public function closeNcr(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        $ncr = $this->ncr($request, $id);
        if ($ncr->stage !== 'InExecution') {
            return response()->json(['message' => __('hseq.ncr_not_in_execution')], 422);
        }

        $late = QualityFlow::isLate($ncr);
        $data = $request->validate([
            'what_was_done' => ['required', 'string', 'max:2000'],
            'photo'         => ['required', 'image', 'max:8192'],
            'late_reason'   => [$late ? 'required' : 'nullable', 'string', 'max:1000'],
        ], [
            'photo.required'       => __('hseq.proof_required'),
            'late_reason.required' => __('hseq.ncr_late_reason'),
        ], __('hseq.quality_attrs'));

        $path = $request->file('photo')->store("nonconformities/{$ncr->id}", 'public');

        try {
            DB::transaction(function () use ($ncr, $data, $late, $path, $user) {
                DB::table('nonconformities')->where('id', $ncr->id)->update([
                    'what_was_done'    => trim($data['what_was_done']),
                    'proof_photo_path' => $path,
                    'late_reason'      => $late ? trim($data['late_reason']) : null,
                    'closed_at'        => now()->toDateString(),
                    'stage'            => 'Closed',
                    'updated_at'       => now(),
                ]);
                $note = 'ما تم: ' . trim($data['what_was_done'])
                    . ($late ? "\nسبب التأخير: " . trim($data['late_reason']) : '');
                QualityFlow::transition('nonconformity', $ncr->id, 'InExecution', 'Closed', $user->id, $note);
                QualityFlow::systemMessage($ncr->id, 'Closed', "أُقفل إجراء الحالة {$ncr->reference_no}.\n{$note}");
                QualityFlow::log($user->id, "إقفال إجراء حالة عدم المطابقة {$ncr->reference_no}" . ($late ? ' (متأخر)' : ''));
            });
        } catch (\Throwable $e) {
            Storage::disk('public')->delete($path);
            throw $e;
        }

        return response()->json($this->ncrDetail($this->ncr($request, $id)));
    }

    // ---------------------------------------------------------------

    private function validateAudit(Request $request): array
    {
        $d = $request->validate([
            'type'       => ['required', Rule::in(['Internal', 'External'])],
            'discipline' => ['required', Rule::in(['Safety', 'Health', 'Environment', 'ProcessSafety', 'Quality', 'Integrated'])],
            'auditee'    => ['required', Rule::in(['Company', 'Contractor'])],
            'topic'      => ['required', 'string', 'max:255'],
            'team'       => ['required', 'string', 'max:255'],
            'audit_date' => ['required', 'date', 'before_or_equal:today'],   // «التدقيق تم فعلًا»
            'result'     => ['required', 'string', 'max:5000'],
        ], [], __('hseq.quality_attrs'));

        return array_map(fn ($v) => is_string($v) ? trim($v) : $v, $d);
    }

    private function validateNcr(Request $request): array
    {
        $d = $request->validate([
            'title'             => ['required', 'string', 'max:255'],
            'classification'    => ['required', 'in:Major,Minor,Observation'],                       // سجل الشركة F-122
            'location'          => ['nullable', 'string', 'max:255'],                                // الموقع (المنطقة)
            'equipment_tag'     => ['nullable', 'string', 'max:100'],                                // رقم المعدة
            'description'       => ['required', 'string', 'max:5000'],
            'corrective_action' => ['required', 'string', 'max:5000'],
            'preventive_action' => ['nullable', 'string', 'max:5000'],   // اختياري (P-030)
            'department_id'     => ['required', 'integer', Rule::exists('departments', 'id')->where('is_active', true)],
            'nc_date'           => ['required', 'date', 'before_or_equal:today'],
            'due_date'          => ['nullable', 'date', 'after_or_equal:nc_date'],   // اختياري (A-14)
        ], [], __('hseq.quality_attrs'));
        $d['due_date'] = $d['due_date'] ?? null;
        $d['preventive_action'] = trim((string) ($d['preventive_action'] ?? '')) ?: null;
        $d['location'] = trim((string) ($d['location'] ?? '')) ?: null;
        $d['equipment_tag'] = trim((string) ($d['equipment_tag'] ?? '')) ?: null;

        return array_map(fn ($v) => is_string($v) ? trim($v) : $v, $d);
    }

    /** القيم المكتوبة قبل في خانة (location أو equipment_tag) لحالات الحقل، الأكثر استعمالًا أول */
    private function distinctValues(string $site, string $column): array
    {
        return DB::table('nonconformities as n')
            ->join('audits as a', 'a.id', '=', 'n.audit_id')
            ->where('a.site_code', $site)
            ->whereNotNull("n.{$column}")
            ->where("n.{$column}", '!=', '')
            ->selectRaw("MIN(n.{$column}) as v, COUNT(*) as c")
            ->groupByRaw("LOWER(n.{$column})")
            ->orderByDesc('c')
            ->limit(200)
            ->pluck('v')
            ->all();
    }

    /**
     * لو الموقع أو رقم المعدة مكتوب قبل بحروف مختلفة (e2 area / E2 Area)،
     * نحفظوه بنفس الكتابة الموجودة، باش ما يتكررش في الاقتراحات.
     */
    private function canonical(string $site, array $data): array
    {
        foreach (['location', 'equipment_tag'] as $col) {
            if (empty($data[$col])) {
                continue;
            }
            $existing = DB::table('nonconformities as n')
                ->join('audits as a', 'a.id', '=', 'n.audit_id')
                ->where('a.site_code', $site)
                ->whereRaw("LOWER(n.{$col}) = ?", [mb_strtolower($data[$col])])
                ->orderBy('n.id')
                ->value("n.{$col}");
            if ($existing) {
                $data[$col] = $existing;
            }
        }

        return $data;
    }

    /** تدقيق من حقل المنسق، وإلا 404 */
    private function audit(Request $request, int $id): object
    {
        $a = DB::table('audits')->where('id', $id)->where('site_code', $request->user()->site_code)->first();
        abort_if(! $a, 404);

        return $a;
    }

    /** حالة عدم مطابقة من حقل المنسق (عبر تدقيقها)، وإلا 404 */
    private function ncr(Request $request, int $id): object
    {
        $n = DB::table('nonconformities as n')
            ->join('audits as a', 'a.id', '=', 'n.audit_id')
            ->leftJoin('departments as d', 'd.id', '=', 'n.department_id')
            ->where('n.id', $id)
            ->where('a.site_code', $request->user()->site_code)
            ->first(['n.*', 'a.site_code', 'a.reference_no as audit_ref', 'a.topic as audit_topic',
                'a.type as audit_type', 'a.stage as audit_stage', 'd.name as department']);
        abort_if(! $n, 404);

        return $n;
    }

    private function auditRow(object $a): array
    {
        return [
            'id'            => $a->id,
            'reference_no'  => $a->reference_no,
            'type'          => $a->type,
            'discipline'    => $a->discipline,
            'auditee'       => $a->auditee,
            'topic'         => $a->topic,
            'audit_date'    => $a->audit_date,
            'stage'         => $a->stage,
            'return_reason' => $a->return_reason,
            'created_at'    => $a->created_at,
        ];
    }

    private function ncrRow(object $n): array
    {
        return [
            'id'             => $n->id,
            'reference_no'   => $n->reference_no,
            'title'          => $n->title,
            'classification' => $n->classification ?? null,   // Major / Minor / Observation
            'stage'          => $n->stage,
            'due_date'       => $n->due_date,
            'is_late'        => QualityFlow::isLate($n),
            'return_reason'  => $n->return_reason,
        ];
    }

    private function auditDetail(object $a): array
    {
        $ncrs = DB::table('nonconformities')->where('audit_id', $a->id)->orderBy('id')
            ->get(['id', 'reference_no', 'title', 'classification', 'stage', 'due_date', 'return_reason']);

        return $this->auditRow($a) + [
            'team'            => $a->team,
            'result'          => $a->result,
            'created_by'      => DB::table('users')->where('id', $a->created_by)->value('name'),
            'editable'        => $a->stage === 'SiteCoordinator',   // مُرجَع للتصحيح
            'can_add_ncr'     => $a->stage !== 'Closed',            // UC-31: التدقيق لم يُغلق
            'nonconformities' => $ncrs->map(fn ($n) => $this->ncrRow($n))->values(),
        ];
    }

    private function ncrDetail(object $n): array
    {
        return $this->ncrRow($n) + [
            'location'          => $n->location,             // الموقع (المنطقة)
            'equipment_tag'     => $n->equipment_tag,        // رقم المعدة
            'description'       => $n->description,
            'corrective_action' => $n->corrective_action,
            'preventive_action' => $n->preventive_action,
            'department_id'     => $n->department_id,
            'department'        => $n->department,
            'nc_date'           => $n->nc_date,
            'what_was_done'     => $n->what_was_done,
            'proof_photo_path'  => $n->proof_photo_path,
            'closed_at'         => $n->closed_at,
            'late_reason'       => $n->late_reason,
            'created_at'        => $n->created_at,
            'editable'          => $n->stage === 'SiteCoordinator',
            'can_close'         => $n->stage === 'InExecution',   // FR-110
            'audit'             => [
                'id'           => $n->audit_id,
                'reference_no' => $n->audit_ref,
                'topic'        => $n->audit_topic,
                'type'         => $n->audit_type,
                'stage'        => $n->audit_stage,
            ],
        ];
    }

    /** أرقام للرئيسية: المُرجَع للتصحيح، والحالات التي تنتظر إقفال إجرائها */
    private function counts(string $site): array
    {
        $ncr = fn () => DB::table('nonconformities as n')->join('audits as a', 'a.id', '=', 'n.audit_id')
            ->where('a.site_code', $site);

        return [
            'returned' => DB::table('audits')->where('site_code', $site)->where('stage', 'SiteCoordinator')->count()
                + $ncr()->where('n.stage', 'SiteCoordinator')->count(),
            'to_close' => $ncr()->where('n.stage', 'InExecution')->count(),
            'late'     => $ncr()->where('n.stage', '!=', 'Closed')->whereNotNull('n.due_date')
                ->where('n.due_date', '<', now()->toDateString())->count(),
        ];
    }
}