<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * أزرار صفحة البلاغ في الإدارة (FR-33 إلى FR-38):
 * - POST /hq/cases/{id}/claim     UC-48: أخصائي التقارير – الإدارة يستلم البلاغ (FR-34)
 * - POST /hq/cases/{id}/forward   UC-10: إحالة للمرحلة التالية (الأخصائي ← المنسق ← المراقب ← المدير)
 * - POST /hq/cases/{id}/approve   UC-11: الاعتماد النهائي من مدير الإدارة (FR-35)
 * - POST /hq/cases/{id}/return    UC-12: إرجاع للمرحلة السابقة بسبب مكتوب (FR-36، FR-37)
 * لا تغيّر أي منها بيانات البلاغ (FR-32)، عدا «لا يتطلب إجراءً إضافيًا» من منسق الإدارة.
 */
class CaseReviewController extends Controller
{
    /** المرحلة التالية عند الإحالة */
    private const NEXT = [
        'HQReview'        => 'HQConfirm',
        'HQConfirm'       => 'MonitorApproval',
        'MonitorApproval' => 'ManagerApproval',
    ];

    /** المرحلة السابقة عند الإرجاع (BR-02) */
    private const PREVIOUS = [
        'HQReview'        => 'SiteReview',      // إلى منسق HSEQ – الحقل
        'HQConfirm'       => 'HQReview',
        'MonitorApproval' => 'HQConfirm',
        'ManagerApproval' => 'MonitorApproval',
    ];

    /** الإجراءات التي لم تُغلق بعد */
    private const OPEN_ACTION = ['NotSubmitted', 'AwaitingManagerClose', 'ReturnedToSpecialist'];

    // POST /hq/cases/{id}/claim — UC-48
    public function claim(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        abort_unless($user->role === 'HQReportsSpecialist', 403);
        $c = $this->mine($request, $id, claimRequired: false);

        // 2أ: استلمه أخصائي آخر قبله
        if ($c->claimed_by && (int) $c->claimed_by !== (int) $user->id) {
            $name = DB::table('users')->where('id', $c->claimed_by)->value('name');

            return response()->json(['message' => __('hseq.already_claimed', ['name' => $name])], 409);
        }
        if ((int) $c->claimed_by === (int) $user->id) {
            return response()->json(['id' => $c->id, 'claimed' => true]);   // مستلم من قبل
        }

        DB::transaction(function () use ($c, $user) {
            // الشرط داخل التحديث نفسه يمنع استلام اثنين في نفس اللحظة
            $done = DB::table('cases')->where('id', $c->id)->whereNull('claimed_by')
                ->update(['claimed_by' => $user->id, 'updated_at' => now()]);
            if (! $done) {
                abort(response()->json(['message' => __('hseq.already_claimed', ['name' => '—'])], 409));
            }
            $this->transition($c, 'HQReview', 'HQReview', $user->id, 'استلام البلاغ');
            $this->audit($user->id, "استلام البلاغ {$c->reference_no}");
        });

        return response()->json(['id' => $c->id, 'claimed' => true]);
    }

    // POST /hq/cases/{id}/forward {no_actions?} — UC-10
    public function forward(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $c = $this->mine($request, $id);
        abort_unless(isset(self::NEXT[$c->stage]), 422, __('hseq.not_in_review'));
        $to = self::NEXT[$c->stage];

        $update = ['stage' => $to, 'return_reason' => null, 'updated_at' => now()];

        // 3أ: منسق الإدارة والبلاغ بلا إجراءات ← يحدّد «لا يتطلب إجراءً إضافيًا» قبل الإحالة
        if ($c->stage === 'HQConfirm' && $this->actionsCount($c->id) === 0) {
            if (! $request->boolean('no_actions')) {
                throw ValidationException::withMessages(['no_actions' => __('hseq.no_actions_required')]);
            }
            $update['requires_actions'] = false;
        }

        DB::transaction(function () use ($c, $to, $update, $user, $notifier) {
            DB::table('cases')->where('id', $c->id)->update($update);
            $note = isset($update['requires_actions']) ? 'لا يتطلب إجراءً إضافيًا' : null;
            $this->transition($c, $c->stage, $to, $user->id, $note);
            $this->audit($user->id, "إحالة البلاغ {$c->reference_no} إلى «{$to}»");
            $notifier->hqForwarded((int) $c->id, (string) $c->reference_no, $to);
        });

        return response()->json(['id' => $c->id, 'stage' => $to]);
    }

    // POST /hq/cases/{id}/approve — UC-11 / FR-35
    public function approve(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $c = $this->mine($request, $id);
        abort_unless($c->stage === 'ManagerApproval', 422, __('hseq.not_in_review'));

        // له إجراءات مفتوحة ← «معتمد – قيد التنفيذ»، وإلا يُغلق مباشرة (3أ)
        $open = DB::table('case_actions')->where('case_id', $c->id)->whereIn('closure_stage', self::OPEN_ACTION)->exists();
        $to = $open ? 'InExecution' : 'Closed';

        DB::transaction(function () use ($c, $to, $user, $notifier) {
            DB::table('cases')->where('id', $c->id)->update(['stage' => $to, 'return_reason' => null, 'updated_at' => now()]);
            $this->transition($c, 'ManagerApproval', $to, $user->id, 'الاعتماد النهائي');
            $this->audit($user->id, "الاعتماد النهائي للبلاغ {$c->reference_no}".($to === 'Closed' ? ' وإغلاقه' : ''));
            $notifier->hqApproved((int) $c->id, (string) $c->reference_no, (int) $c->created_by, $to);
        });

        return response()->json(['id' => $c->id, 'stage' => $to]);
    }

    // POST /hq/cases/{id}/return {reason} — UC-12
    public function sendBack(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $c = $this->mine($request, $id);
        abort_unless(isset(self::PREVIOUS[$c->stage]), 422, __('hseq.not_in_review'));

        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']], [
            'reason.required' => __('hseq.return_reason_required'),
        ]);
        $reason = trim($data['reason']);
        if ($reason === '') {
            throw ValidationException::withMessages(['reason' => __('hseq.return_reason_required')]);
        }
        $to = self::PREVIOUS[$c->stage];

        DB::transaction(function () use ($c, $to, $reason, $user, $notifier) {
            DB::table('cases')->where('id', $c->id)->update(['stage' => $to, 'return_reason' => $reason, 'updated_at' => now()]);
            $this->transition($c, $c->stage, $to, $user->id, 'سبب الإرجاع: '.$reason);

            // FR-37: يُكتب السبب في المحادثة إن كانت مفتوحة
            $chat = DB::table('chats')->where('subject_type', 'case')->where('subject_id', $c->id)->first();
            if ($chat) {
                DB::table('messages')->insert([
                    'chat_id'       => $chat->id,
                    'user_id'       => $user->id,
                    'text'          => 'أُرجع البلاغ. سبب الإرجاع: '.$reason,
                    'stage_at_time' => $c->stage,
                    'is_system'     => true,
                    'sent_at'       => now(),
                ]);
                DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);
            }

            $this->audit($user->id, "إرجاع البلاغ {$c->reference_no} إلى «{$to}»: {$reason}");
            $notifier->hqReturned((int) $c->id, (string) $c->reference_no, $to, (string) $c->site_code, $c->claimed_by ? (int) $c->claimed_by : null, $reason);
        });

        return response()->json(['id' => $c->id, 'stage' => $to]);
    }

    // ---------------------------------------------------------------

    /**
     * البلاغ في مرحلة المستخدم، وإلا 404 أو 422.
     * أخصائي التقارير – الإدارة: لازم يكون استلمه هو قبل أي عمل (FR-34).
     */
    private function mine(Request $request, int $id, bool $claimRequired = true): object
    {
        $user = $request->user();
        $c = DB::table('cases')->where('id', $id)->where('is_archived', false)->first();
        abort_if(! $c, 404);

        if ((InboxController::STAGE[$user->role] ?? null) !== $c->stage) {
            abort(response()->json(['message' => __('hseq.not_in_review')], 422));
        }

        if ($user->role === 'HQReportsSpecialist' && $claimRequired) {
            if (! $c->claimed_by) {
                abort(response()->json(['message' => __('hseq.claim_first')], 422));
            }
            if ((int) $c->claimed_by !== (int) $user->id) {
                $name = DB::table('users')->where('id', $c->claimed_by)->value('name');
                abort(response()->json(['message' => __('hseq.already_claimed', ['name' => $name])], 409));
            }
        }

        return $c;
    }

    private function actionsCount(int $caseId): int
    {
        return DB::table('case_actions')->where('case_id', $caseId)->count();
    }

    /** سطر في المسار (FR-38) */
    private function transition(object $c, string $from, string $to, int $userId, ?string $note = null): void
    {
        DB::table('stage_transitions')->insert([
            'subject_type' => 'case',
            'subject_id'   => $c->id,
            'from_stage'   => $from,
            'to_stage'     => $to,
            'user_id'      => $userId,
            'note'         => $note,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }

    /** سطر في سجل التدقيق (FR-38، FR-128) */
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