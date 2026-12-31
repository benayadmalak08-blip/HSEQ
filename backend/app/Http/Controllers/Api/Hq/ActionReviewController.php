<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * UC-15 / FR-43، FR-44، FR-45: مدير الإدارة يغلق الإجراء المؤكد أو يرجعه للأخصائي.
 * - POST /hq/actions/{id}/close           يغلق الإجراء بتاريخ اليوم
 * - POST /hq/actions/{id}/return {reason} يرجعه للأخصائي مفتوحًا بسبب مكتوب
 * يُكتب كل منهما في المسار والمحادثة وسجل التدقيق، ويُرسل إشعار للأخصائي.
 * وعند إغلاق آخر إجراء يُغلق البلاغ تلقائيًا (FR-45).
 */
class ActionReviewController extends Controller
{
    /** الإجراءات التي لم تُغلق بعد */
    private const OPEN = ['NotSubmitted', 'AwaitingManagerClose', 'ReturnedToSpecialist'];

    // POST /hq/actions/{id}/close
    public function close(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        [$a, $c] = $this->awaiting($request, $id);
        $user = $request->user();

        $caseClosed = DB::transaction(function () use ($a, $c, $user, $notifier) {
            DB::table('case_actions')->where('id', $a->id)->update([
                'closure_stage' => 'Closed',
                'closed_at'     => now()->toDateString(),
                'updated_at'    => now(),
            ]);

            $note = 'إغلاق الإجراء: '.$this->short($a->description);
            $this->transition($c->id, 'InExecution', 'InExecution', $user->id, $note);
            $this->chat($c, $user->id, 'أُغلق الإجراء «'.$this->short($a->description).'».');
            $this->audit($user->id, "إغلاق إجراء في البلاغ {$c->reference_no}");
            $notifier->actionClosed((int) $c->id, (string) $c->reference_no, (int) $c->created_by);

            // FR-45: آخر إجراء ← يُغلق البلاغ تلقائيًا
            $stillOpen = DB::table('case_actions')->where('case_id', $c->id)->whereIn('closure_stage', self::OPEN)->exists();
            if ($stillOpen) {
                return false;
            }

            DB::table('cases')->where('id', $c->id)->update(['stage' => 'Closed', 'updated_at' => now()]);
            $this->transition($c->id, 'InExecution', 'Closed', null, 'أُغلقت كل الإجراءات', true);
            $this->audit(null, "إغلاق البلاغ {$c->reference_no} تلقائيًا بعد إغلاق كل إجراءاته", true);
            $notifier->caseAutoClosed((int) $c->id, (string) $c->reference_no, (int) $c->created_by);

            return true;
        });

        return response()->json(['id' => $a->id, 'closure_stage' => 'Closed', 'case_closed' => $caseClosed]);
    }

    // POST /hq/actions/{id}/return {reason}
    public function sendBack(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        [$a, $c] = $this->awaiting($request, $id);
        $user = $request->user();

        // 3ب: الإرجاع دون سبب ← يطلب السبب
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']], [
            'reason.required' => __('hseq.return_reason_required'),
        ]);
        $reason = trim($data['reason']);
        if ($reason === '') {
            throw ValidationException::withMessages(['reason' => __('hseq.return_reason_required')]);
        }

        DB::transaction(function () use ($a, $c, $user, $reason, $notifier) {
            DB::table('case_actions')->where('id', $a->id)->update([
                'closure_stage' => 'ReturnedToSpecialist',
                'return_reason' => $reason,
                'updated_at'    => now(),
            ]);

            $this->transition($c->id, 'InExecution', 'InExecution', $user->id,
                'إرجاع الإجراء «'.$this->short($a->description).'». السبب: '.$reason);
            $this->chat($c, $user->id, 'أُرجع الإجراء «'.$this->short($a->description).'» للأخصائي. السبب: '.$reason);
            $this->audit($user->id, "إرجاع إجراء في البلاغ {$c->reference_no}: {$reason}");
            $notifier->actionReturned((int) $c->id, (string) $c->reference_no, (int) $c->created_by, $reason);
        });

        return response()->json(['id' => $a->id, 'closure_stage' => 'ReturnedToSpecialist']);
    }

    // ---------------------------------------------------------------

    /** الإجراء «بانتظار إغلاق المدير» وبلاغه «قيد التنفيذ»، وإلا 404 أو 422 */
    private function awaiting(Request $request, int $id): array
    {
        abort_unless($request->user()->role === 'DepartmentManager', 403);

        $a = DB::table('case_actions')->where('id', $id)->first();
        abort_if(! $a, 404);
        $c = DB::table('cases')->where('id', $a->case_id)->first();

        if ($a->closure_stage !== 'AwaitingManagerClose' || $c->stage !== 'InExecution') {
            abort(response()->json(['message' => __('hseq.action_not_awaiting')], 422));
        }

        return [$a, $c];
    }

    /** أول 60 حرف من وصف الإجراء */
    private function short(string $text): string
    {
        return mb_strlen($text) > 60 ? mb_substr($text, 0, 60).'…' : $text;
    }

    /** سطر في المسار (FR-38) */
    private function transition(int $caseId, string $from, string $to, ?int $userId, string $note, bool $auto = false): void
    {
        DB::table('stage_transitions')->insert([
            'subject_type' => 'case',
            'subject_id'   => $caseId,
            'from_stage'   => $from,
            'to_stage'     => $to,
            'user_id'      => $userId,
            'note'         => $note,
            'is_automatic' => $auto,
            'at'           => now(),
        ]);
    }

    /** رسالة نظام في محادثة البلاغ لو كانت مفتوحة */
    private function chat(object $c, int $userId, string $text): void
    {
        $chat = DB::table('chats')->where('subject_type', 'case')->where('subject_id', $c->id)->first();
        if (! $chat) {
            return;
        }
        DB::table('messages')->insert([
            'chat_id'       => $chat->id,
            'user_id'       => $userId,
            'text'          => $text,
            'stage_at_time' => $c->stage,
            'is_system'     => true,
            'sent_at'       => now(),
        ]);
        DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);
    }

    /** سطر في سجل التدقيق */
    private function audit(?int $userId, string $text, bool $auto = false): void
    {
        DB::table('audit_logs')->insert([
            'user_id'      => $userId,
            'description'  => $text,
            'is_automatic' => $auto,
            'at'           => now(),
        ]);
    }
}