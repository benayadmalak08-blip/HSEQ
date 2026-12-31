<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Api\Site\ShowMyCaseController;
use App\Support\WeeklyFigures as WF;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * GET /hq/cases/{id}: صفحة البلاغ لأدوار الإدارة (UC-40، FR-32)
 * نفس بيانات تفاصيل البلاغ في التطبيق (الحدث، التصنيف، الخطورة، التحقيق، الإجراءات،
 * الصور، سجل التعديلات)، للقراءة فقط، لأي حقل، بعد وصوله إلى الإدارة.
 */
class ShowCaseController extends ShowMyCaseController
{
    public function __invoke(Request $request, int $id): JsonResponse
    {
        $data = parent::__invoke($request, $id)->getData(true);

        // زيادات تخص الإدارة: اسم الحقل، ومن استلمه
        $extra = DB::table('cases as c')
            ->join('sites as s', 's.code', '=', 'c.site_code')
            ->leftJoin('users as u', 'u.id', '=', 'c.claimed_by')
            ->leftJoin('users as cr', 'cr.id', '=', 'c.created_by')
            ->where('c.id', $id)
            ->first(['s.name as site', 'c.claimed_by', 'u.name as claimed_by_name', 'cr.name as created_by_name', 'c.is_imported']);
        // الإجراءات بتفاصيل الإغلاق (FR-43): رسالة الأخصائي وصورة الإثبات وسبب الإرجاع وتاريخ الإغلاق
        $data['actions'] = DB::table('case_actions as a')
            ->join('departments as d', 'd.id', '=', 'a.department_id')
            ->where('a.case_id', $id)
            ->orderBy('a.id')
            ->get(['a.id', 'a.description', 'a.type', 'a.due_date', 'a.closure_stage', 'd.name as department',
                'a.manager_message', 'a.proof_photo_path', 'a.return_reason', 'a.closed_at', 'a.late_reason'])
            ->map(fn ($a) => [
                'id'               => $a->id,
                'description'      => $a->description,
                'type'             => $a->type,
                'due_date'         => substr((string) $a->due_date, 0, 10),
                'closure_stage'    => $a->closure_stage,
                'department'       => $a->department,
                'manager_message'  => $a->manager_message,
                'proof_photo_path' => $a->proof_photo_path,
                'return_reason'    => $a->return_reason,
                'closed_at'        => $a->closed_at ? substr((string) $a->closed_at, 0, 10) : null,
                'late_reason'      => $a->late_reason,
            ])->all();
            
        return response()->json($data + [
            'site'          => $extra->site,
            'created_by'    => $extra->created_by_name,
            'claimed_by'    => $extra->claimed_by ? ['id' => $extra->claimed_by, 'name' => $extra->claimed_by_name] : null,
            'is_imported'   => (bool) $extra->is_imported,
        ]);
    }

    /** الإدارة ترى البلاغ بعد وصوله إليها فقط (لا المسودة ولا ما عند منسق الحقل) */
    protected function scope($query, Request $request): void
    {
        $query->whereIn('c.stage', WF::AT_HQ);
    }
}