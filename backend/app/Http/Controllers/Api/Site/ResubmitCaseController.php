<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Http\Requests\ResubmitCaseRequest;
use App\Services\CaseNotifier;
use App\Support\CaseEditLog;
use App\Support\RiskLevel;
use App\Support\TableRow;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Throwable;

/**
 * POST /cases/mine/{id}/resubmit: يعدّل الأخصائي البلاغ المُرجَع إليه ويعيد إرساله
 * إلى منسق HSEQ – الحقل (جدول الفاعلين: «ويعدّل المُرجَع منها ويعيد إرساله»).
 * البلاغ المُرجَع = مرحلة Draft ومعه سبب الإرجاع.
 * لا يتغيّر نوع البلاغ ولا رقمه المرجعي (الرقم فيه النوع، FR-19).
 */
class ResubmitCaseController extends Controller
{
    public function __invoke(ResubmitCaseRequest $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $case = DB::table('cases')->where('id', $id)->where('created_by', $user->id)->first();
        abort_if(! $case, 404);

        if ($case->stage !== 'Draft' || trim((string) $case->return_reason) === '') {
            abort(response()->json(['message' => __('hseq.case_not_returned')], 422));
        }

        $data = $request->validated();
        if ($data['case_type_code'] !== $case->case_type_code) {
            throw ValidationException::withMessages(['case_type_code' => __('hseq.case_type_locked')]);
        }

        // الصور: الباقية + الجديدة لا تتجاوز 5
        $keep = DB::table('case_photos')->where('case_id', $case->id)
            ->whereIn('id', $data['keep_photos'] ?? [])->pluck('id')->all();
        if (count($keep) + count($request->file('photos', [])) > 5) {
            throw ValidationException::withMessages(['photos' => __('hseq.photos_max')]);
        }

        $stored = [];
        $removed = [];
        try {
            DB::transaction(function () use ($request, $data, $case, $user, $keep, $notifier, &$stored, &$removed) {
                $before = CaseEditLog::snapshot($case->id);   // لقطة قبل التعديل (FR-28)
                $actions = $data['actions'] ?? [];

                DB::table('cases')->where('id', $case->id)->update([
                    'golden_rule_id'          => $data['golden_rule_id'] ?? null,
                    'concerned_department_id' => $data['concerned_department_id'],
                    'event_department_id'     => $data['event_department_id'],
                    'title'                   => $data['title'],
                    'description'             => $data['description'] ?? null,
                    'domain'                  => $data['domain'],
                    'event_date'              => $data['event_date'],
                    'event_time'              => $data['event_time'],
                    'event_site'              => trim($data['event_site']),
                    'location'                => $data['location'],
                    'latitude'                => $data['lat'],
                    'longitude'               => $data['lng'],
                    'equipment'               => $data['equipment'],
                    'activity'                => $data['activity'],
                    'contractor_name'         => $data['contractor_name'],
                    'potential_outcome'       => $data['potential_outcome'] ?? null,
                    'immediate_action'        => $data['immediate_action'] ?? null,
                    'likelihood'              => $data['likelihood'],
                    'severity'                => $data['severity'],
                    'requires_actions'        => count($actions) > 0,
                    'stage'                   => 'SiteReview',
                    'return_reason'           => null,   // السبب يبقى في المسار (stage_transitions)
                    'updated_at'              => now(),
                ]);

                // تفاصيل الحادث تُستبدل
                if ($case->case_type_code === 'INC') {
                    DB::table('incident_details')->where('case_id', $case->id)->delete();
                    DB::table('incident_details')->insert(TableRow::make('incident_details',
                        ['case_id' => $case->id] + StoreCaseController::cleanIncidentData($data['incident'])));
                }

                // الصور المحذوفة، ثم الجديدة
                $gone = DB::table('case_photos')->where('case_id', $case->id)->whereNotIn('id', $keep);
                $removed = $gone->pluck('path')->all();
                $gone->delete();
                foreach ($request->file('photos', []) as $photo) {
                    $path = $photo->store("cases/{$case->id}", 'public');
                    $stored[] = $path;
                    DB::table('case_photos')->insert(TableRow::make('case_photos', [
                        'case_id'     => $case->id,
                        'path'        => $path,
                        'attached_at' => now(),
                    ]));
                }

                // الإجراءات المقترحة تُستبدل (في المسودة لا توجد إجراءات من غير الأخصائي)
                DB::table('case_actions')->where('case_id', $case->id)->delete();
                foreach ($actions as $a) {
                    DB::table('case_actions')->insert(TableRow::make('case_actions', [
                        'case_id'       => $case->id,
                        'department_id' => $a['department_id'],
                        'description'   => $a['description'],
                        'type'          => $a['type'],
                        'due_date'      => $a['due_date'],
                    ]));
                }

                // FR-28: كل تعديل على البلاغ يُسجَّل، ومنها تعديل الأخصائي للمُرجَع
                CaseEditLog::record($case->id, $user->id, $before, CaseEditLog::snapshot($case->id));

                DB::table('stage_transitions')->insert([
                    'subject_type' => 'case',
                    'subject_id'   => $case->id,
                    'from_stage'   => 'Draft',
                    'to_stage'     => 'SiteReview',
                    'user_id'      => $user->id,
                    'note'         => null,
                    'is_automatic' => false,
                    'at'           => now(),
                ]);

                DB::table('audit_logs')->insert([
                    'user_id'      => $user->id,
                    'description'  => "تعديل البلاغ المُرجَع {$case->reference_no} وإعادة إرساله إلى منسق HSEQ – الحقل",
                    'is_automatic' => false,
                    'at'           => now(),
                ]);

                $notifier->resubmittedCase($case->id, (string) $case->reference_no, $case->site_code);
            });
        } catch (Throwable $e) {
            if ($stored) {
                Storage::disk('public')->delete($stored);
            }
            throw $e;
        }

        // الملفات المحذوفة تُمسح بعد نجاح الحفظ فقط
        if ($removed) {
            Storage::disk('public')->delete($removed);
        }

        $c = DB::table('cases')->find($case->id);
        $score = RiskLevel::score($c->likelihood, $c->severity);

        return response()->json([
            'id'           => $c->id,
            'reference_no' => $c->reference_no,
            'stage'        => $c->stage,
            'risk_score'   => $score,
            'risk_level'   => RiskLevel::level($score),
        ]);
    }
}