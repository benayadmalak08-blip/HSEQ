<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\QualityFigures;
use App\Support\QualityFlow;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * مسار الجودة في الإدارة (لوحة التحكم): API فقط، والشاشات لاحقًا.
 * منسق الجودة: UC-20 مراجعة وإحالة لمدير الإدارة، أو UC-57 إرجاع لمنسق HSEQ – الحقل.
 * مدير الإدارة: UC-56 اعتماد (يغلق التدقيق، أو ينقل الحالة إلى «معتمد – قيد التنفيذ»)،
 * أو UC-57 إرجاع لمنسق الجودة. (FR-107، FR-108، FR-109)
 */
class QualityReviewController extends Controller
{
    // GET /hq/quality/pending — العناصر في مرحلة المستخدم من جميع الحقول
    public function pending(Request $request): JsonResponse
    {
        $stages = QualityFlow::stagesOf($request->user()->role);

        $audits = DB::table('audits as a')
            ->whereIn('a.stage', $stages ?: ['-'])
            ->orderBy('a.updated_at')
            ->get(['a.id', 'a.reference_no', 'a.site_code', 'a.type', 'a.discipline', 'a.auditee', 'a.topic as title', 'a.stage', 'a.return_reason', 'a.updated_at'])
            ->map(fn ($r) => ['type' => 'audit'] + (array) $r);

        $ncrs = DB::table('nonconformities as n')
            ->join('audits as a', 'a.id', '=', 'n.audit_id')
            ->whereIn('n.stage', $stages ?: ['-'])
            ->orderBy('n.updated_at')
            ->get(['n.id', 'n.reference_no', 'a.site_code', 'a.reference_no as audit_ref', 'n.title', 'n.classification', 'n.stage', 'n.due_date', 'n.return_reason', 'n.updated_at'])
            ->map(fn ($r) => ['type' => 'nonconformity', 'is_late' => QualityFlow::isLate($r)] + (array) $r);

        return response()->json(['items' => $audits->concat($ncrs)->values()]);
    }

    // GET /hq/quality/figures?from=YYYY-MM-DD&to=YYYY-MM-DD
    // القسم 2 «Audits and Assessments» في التقرير الأسبوعي المجمّع (ويصلح للشهري المجمّع)
    public function figures(Request $request): JsonResponse
    {
        $data = $request->validate([
            'from' => ['required', 'date'],
            'to'   => ['required', 'date', 'after_or_equal:from'],
        ]);

        return response()->json(QualityFigures::period(
            date('Y-m-d', strtotime($data['from'])),
            date('Y-m-d', strtotime($data['to'])),
        ));
    }

    // GET /hq/quality/{type}/{id} — UC-55
    public function show(string $type, int $id): JsonResponse
    {
        $row = $this->subject($type, $id);

        $extra = $type === 'audit'
            ? ['nonconformities' => DB::table('nonconformities')->where('audit_id', $id)->orderBy('id')
                ->get(['id', 'reference_no', 'title', 'classification', 'stage', 'due_date'])]
            : ['audit' => DB::table('audits')->where('id', $row->audit_id)
                ->first(['id', 'reference_no', 'type', 'discipline', 'auditee', 'topic', 'audit_date', 'team', 'result', 'stage'])];

        return response()->json(['type' => $type, 'item' => $row] + $extra);
    }

    // POST /hq/quality/{type}/{id}/forward — منسق الجودة: إحالة · مدير الإدارة: اعتماد
    public function forward(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $row = $this->subject($type, $id);
        if (! $this->holds($user->role, $row->stage)) {
            return response()->json(['message' => __('hseq.not_in_review')], 422);
        }

        $to = QualityFlow::next($type, $row->stage);
        DB::transaction(function () use ($type, $row, $to, $user, $notifier) {
            DB::table(QualityFlow::TABLES[$type])->where('id', $row->id)->update([
                'stage'         => $to,
                'return_reason' => null,
                'updated_at'    => now(),
            ]);
            QualityFlow::transition($type, $row->id, $row->stage, $to, $user->id);
            // رسالة من النظام في محادثة الحالة عند كل تغيّر مرحلة
            if ($type === 'nonconformity') {
                QualityFlow::systemMessage($row->id, $to, $row->stage === 'QualityReview'
                    ? "أحال منسق الجودة الحالة {$row->reference_no} لمدير الإدارة للاعتماد."
                    : "اعتمد مدير الإدارة الحالة {$row->reference_no}، والإجراء الآن قيد التنفيذ.", $user->id);
            }

            $what = $type === 'audit' ? 'التدقيق' : 'حالة عدم المطابقة';
            if ($row->stage === 'QualityReview') {
                QualityFlow::log($user->id, "إحالة {$what} {$row->reference_no} لمدير الإدارة");
                $notifier->qualityForwarded($type, $row->id, $row->reference_no);
            } else {
                QualityFlow::log($user->id, "اعتماد {$what} {$row->reference_no}");
                $notifier->qualityApproved($type, $row->id, $row->reference_no, $row->site_code);
            }
        });

        return $this->show($type, $id);
    }

    // POST /hq/quality/{type}/{id}/return {reason} — UC-57: إلى المرحلة السابقة بسبب مكتوب
    public function sendBack(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $row = $this->subject($type, $id);
        if (! $this->holds($user->role, $row->stage) || ! isset(QualityFlow::PREVIOUS[$row->stage])) {
            return response()->json(['message' => __('hseq.not_in_review')], 422);
        }
        $reason = trim($request->validate(['reason' => ['required', 'string', 'max:1000']], [
            'reason.required' => __('hseq.return_reason_required'),
        ], __('hseq.quality_attrs'))['reason']);

        $to = QualityFlow::PREVIOUS[$row->stage];
        DB::transaction(function () use ($type, $row, $to, $reason, $user, $notifier) {
            DB::table(QualityFlow::TABLES[$type])->where('id', $row->id)->update([
                'stage'         => $to,
                'return_reason' => $reason,
                'updated_at'    => now(),
            ]);
            QualityFlow::transition($type, $row->id, $row->stage, $to, $user->id, "سبب الإرجاع: {$reason}");
            if ($type === 'nonconformity') {
                QualityFlow::systemMessage($row->id, $to, "أُرجعت الحالة {$row->reference_no}. سبب الإرجاع: {$reason}");
            }
            $what = $type === 'audit' ? 'التدقيق' : 'حالة عدم المطابقة';
            QualityFlow::log($user->id, "إرجاع {$what} {$row->reference_no}: {$reason}");
            $notifier->qualityReturned($type, $row->id, $row->reference_no, $row->site_code, $to, $reason);
        });

        return $this->show($type, $id);
    }

    // ---------------------------------------------------------------

    private function subject(string $type, int $id): object
    {
        abort_unless(isset(QualityFlow::TABLES[$type]), 404);

        $row = $type === 'audit'
            ? DB::table('audits')->where('id', $id)->first()
            : DB::table('nonconformities as n')
                ->join('audits as a', 'a.id', '=', 'n.audit_id')
                ->leftJoin('departments as d', 'd.id', '=', 'n.department_id')
                ->where('n.id', $id)
                ->first(['n.*', 'a.site_code', 'd.name as department']);
        abort_if(! $row, 404);

        return $row;
    }

    /** المراجعة لصاحب المرحلة فقط (منسق الجودة في QualityReview، المدير في ManagerApproval) */
    private function holds(string $role, string $stage): bool
    {
        return in_array($stage, ['QualityReview', 'ManagerApproval'], true)
            && QualityFlow::holder($stage) === $role;
    }
}