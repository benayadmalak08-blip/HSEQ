<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Support\CaseEditLog;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * GET /cases/mine/{id}: بلاغ أرسله المستخدم بكل بياناته (FR-25، FR-26)
 * بنفس أعمدة سجل الشركة: الحدث، التفاصيل، التصنيف، الخطورة، الإجراءات، الصور،
 * وتفاصيل الحادث إن كان من نوع INC.
 */
class ShowMyCaseController extends Controller
{
    public function __invoke(Request $request, int $id): JsonResponse
    {
        $c = DB::table('cases as c')
            ->leftJoin('golden_rules as g', 'g.id', '=', 'c.golden_rule_id')
            ->leftJoin('departments as cd', 'cd.id', '=', 'c.concerned_department_id')
            ->leftJoin('departments as ed', 'ed.id', '=', 'c.event_department_id')
            ->where('c.id', $id)
            ->tap(fn ($q) => $this->scope($q, $request))
            ->first([
                'c.*',
                'g.name as golden_rule',
                'cd.name as concerned_department',
                'ed.name as event_department',
            ]);

        abort_if(! $c, 404);

        // المستورد قد يأتي بدون خطورة
        $score = $c->likelihood && $c->severity ? RiskLevel::score((int) $c->likelihood, (int) $c->severity) : null;

        $incident = $c->case_type_code === 'INC'
            ? DB::table('incident_details')->where('case_id', $c->id)->first()
            : null;

                $photoRows = DB::table('case_photos')
            ->where('case_id', $c->id)
            ->orderBy('id')
            ->get(['id', 'path']);
        $photos = $photoRows->pluck('path');

        $actions = DB::table('case_actions as a')
            ->join('departments as d', 'd.id', '=', 'a.department_id')
            ->where('a.case_id', $c->id)
            ->orderBy('a.id')
            ->get(['a.description', 'a.type', 'a.due_date', 'a.closure_stage', 'a.department_id', 'd.name as department'])
            ->map(fn ($a) => [
                'description'   => $a->description,
                'type'          => $a->type,
                'due_date'      => substr((string) $a->due_date, 0, 10),
                'closure_stage' => $a->closure_stage,
                'department'    => $a->department,
                                'department_id' => $a->department_id,
            ]);

        return response()->json([
            'id'                   => $c->id,
            'reference_no'         => $c->reference_no,
            'type'                 => $c->case_type_code,
            'stage'                => $c->stage,
            'return_reason'        => $c->return_reason,
            'site_code'            => $c->site_code,
            // الحدث
            'domain'               => $c->domain,
            'event_date'           => $c->event_date ? substr((string) $c->event_date, 0, 10) : null,
            'event_time'           => $c->event_time ? substr((string) $c->event_time, 0, 5) : null,
            'event_site'           => $c->event_site,
            'location'             => $c->location,
            'latitude'             => $c->latitude !== null ? (float) $c->latitude : null,
            'longitude'            => $c->longitude !== null ? (float) $c->longitude : null,
            'equipment'            => $c->equipment,
            'contractor_name'      => $c->contractor_name,
            'activity'             => $c->activity,
            'event_department'     => $c->event_department,
            'event_department_id'  => $c->event_department_id,
            // التفاصيل
            'title'                => $c->title,
            'description'          => $c->description,
            'potential_outcome'    => $c->potential_outcome,
            'immediate_action'     => $c->immediate_action,
            // التصنيف
            'golden_rule'          => $c->golden_rule,
            'golden_rule_id'       => $c->golden_rule_id,
            'concerned_department' => $c->concerned_department,
            'concerned_department_id' => $c->concerned_department_id,
            // الخطورة (الملحق أ)
            'likelihood'           => $c->likelihood,
            'severity'             => $c->severity,
            'risk_score'           => $score,
            'risk_level'           => $score ? RiskLevel::level($score) : null,
            // تفاصيل الحادث (FR-17)
            'incident'             => $incident ? [
                'incident_type'     => $incident->incident_type,
                'estimated_qty_bbl' => $incident->estimated_qty_bbl !== null ? (float) $incident->estimated_qty_bbl : null,
                'spilled_material'  => $incident->spilled_material,
                'gas_qty_mmscf'     => $incident->gas_qty_mmscf !== null ? (float) $incident->gas_qty_mmscf : null,
                'harm_type'         => $incident->harm_type,
                'injured_category'  => $incident->injured_category,
                'grade_or_class'    => $incident->grade_or_class,
                'injury_kind'       => $incident->injury_kind,
                'lost_days'         => $incident->lost_days,
                'caused_shutdown'   => (bool) $incident->caused_shutdown,
                'shutdown_type'     => $incident->shutdown_type,
                'shutdown_hours'    => $incident->shutdown_hours !== null ? (float) $incident->shutdown_hours : null,
                'function'          => $incident->function,
                'immediate_cause'   => $incident->immediate_cause,
                'cause_explanation' => $incident->cause_explanation,
            ] : null,
            'actions'              => $actions,
            'photos'               => $photos,
            'photo_items'          => $photoRows->map(fn ($p) => ['id' => $p->id, 'path' => $p->path]),
            // سجل تعديلات البلاغ (FR-28)
            'edits'                => CaseEditLog::forCase($c->id),
            'created_at'           => $c->created_at,
        ]);
    
}
    /// من يحق له رؤية البلاغ: بلاغاته هو فقط (FR-26). الأرشيف يغيّرها.
    protected function scope($query, Request $request): void
    {
        $query->where('c.created_by', $request->user()->id);
    }
    }