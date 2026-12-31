<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * FR-52: مسار اعتماد التقريرين الأسبوعي والشهري في الإدارة — نفس مراحل البلاغ.
 * - POST /hq/reports/{type}/{id}/forward   الأخصائي ← المنسق ← المراقب ← المدير (UC-10)
 * - POST /hq/reports/{type}/{id}/approve   اعتماد مدير الإدارة ← «مغلق» (UC-11)
 * - POST /hq/reports/{type}/{id}/return    إرجاع للمرحلة السابقة بسبب مكتوب (UC-12)
 * type = weekly_report أو monthly_report. لا استلام في التقارير (UC-48 للبلاغ فقط)،
 * ولا تتغيّر بيانات التقرير في الإدارة.
 */
class ReportReviewController extends Controller
{
    private const TABLES = ['weekly_report' => 'weekly_reports', 'monthly_report' => 'monthly_reports'];

    private const NEXT = [
        'HQReview'        => 'HQConfirm',
        'HQConfirm'       => 'MonitorApproval',
        'MonitorApproval' => 'ManagerApproval',
    ];

    private const PREVIOUS = [
        'HQReview'        => 'SiteReview',      // إلى منسق HSEQ – الحقل
        'HQConfirm'       => 'HQReview',
        'MonitorApproval' => 'HQConfirm',
        'ManagerApproval' => 'MonitorApproval',
    ];

    // POST /hq/reports/{type}/{id}/forward
    public function forward(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->mine($request, $type, $id);
        abort_unless(isset(self::NEXT[$r->stage]), 422, __('hseq.not_in_review'));
        $to = self::NEXT[$r->stage];

        DB::transaction(function () use ($type, $r, $to, $user, $notifier) {
            DB::table(self::TABLES[$type])->where('id', $r->id)->update(['stage' => $to, 'return_reason' => null, 'updated_at' => now()]);
            $this->transition($type, $r->id, $r->stage, $to, $user->id);
            $this->audit($user->id, "إحالة التقرير {$r->reference_no} إلى «{$to}»");
            $notifier->hqForwarded((int) $r->id, (string) $r->reference_no, $to, $type);
        });

        return response()->json(['id' => $r->id, 'stage' => $to]);
    }

    // POST /hq/reports/{type}/{id}/approve
    public function approve(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->mine($request, $type, $id);
        abort_unless($r->stage === 'ManagerApproval', 422, __('hseq.not_in_review'));

        DB::transaction(function () use ($type, $r, $user, $notifier) {
            DB::table(self::TABLES[$type])->where('id', $r->id)->update(['stage' => 'Closed', 'return_reason' => null, 'updated_at' => now()]);
            $this->transition($type, $r->id, 'ManagerApproval', 'Closed', $user->id, 'الاعتماد النهائي');
            $this->audit($user->id, "الاعتماد النهائي للتقرير {$r->reference_no}");
            $notifier->reportApproved($type, (int) $r->id, (string) $r->reference_no, (int) $r->created_by);
        
            // FR-72: آخر حقل اعتُمد تقريره الأسبوعي ← أخصائي التقارير – الإدارة
            if ($type === 'weekly_report') {
                $from = substr((string) $r->period_from, 0, 10);
                $open = DB::table('sites')->where('is_active', true)->whereNotIn('code', DB::table('weekly_reports')
                    ->where('period_from', $from)->where('stage', 'Closed')->select('site_code'))->exists();
                if (! $open) {
                    $f = \Carbon\CarbonImmutable::parse($from, \App\Support\WeeklyFigures::TZ);
                    $cw = DB::table('consolidated_weeklies')->where('period_from', $from)->value('id');
                    $notifier->allSitesApproved(\App\Support\ConsolidatedWeeklyFigures::reference($f),
                        'للأسبوع '.\App\Support\WeeklyFigures::weekNumber($f)[0], $cw ? (int) $cw : null);
                }
            }
                        // FR-72: نفس الشي للشهري
            if ($type === 'monthly_report') {
                $ym = (string) $r->month;
                $open = DB::table('sites')->where('is_active', true)->whereNotIn('code', DB::table('monthly_reports')
                    ->where('month', $ym)->where('stage', 'Closed')->select('site_code'))->exists();
                if (! $open) {
                    $cm = DB::table('consolidated_monthlies')->where('month', $ym)->value('id');
                    $notifier->allSitesApproved(\App\Support\ConsolidatedMonthlyFigures::reference($ym),
                        'لشهر '.$ym, $cm ? (int) $cm : null, 'consolidated_monthly');
                }
            }
            });

        return response()->json(['id' => $r->id, 'stage' => 'Closed']);
    }

    // POST /hq/reports/{type}/{id}/return {reason}
    public function sendBack(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();
        $r = $this->mine($request, $type, $id);
        abort_unless(isset(self::PREVIOUS[$r->stage]), 422, __('hseq.not_in_review'));

        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']], [
            'reason.required' => __('hseq.return_reason_required'),
        ]);
        $reason = trim($data['reason']);
        if ($reason === '') {
            throw ValidationException::withMessages(['reason' => __('hseq.return_reason_required')]);
        }
        $to = self::PREVIOUS[$r->stage];

        DB::transaction(function () use ($type, $r, $to, $reason, $user, $notifier) {
            DB::table(self::TABLES[$type])->where('id', $r->id)->update(['stage' => $to, 'return_reason' => $reason, 'updated_at' => now()]);
            $this->transition($type, $r->id, $r->stage, $to, $user->id, 'سبب الإرجاع: '.$reason);

            // FR-37: يُكتب السبب في المحادثة إن كانت مفتوحة
            $chat = DB::table('chats')->where('subject_type', $type)->where('subject_id', $r->id)->first();
            if ($chat) {
                DB::table('messages')->insert([
                    'chat_id'       => $chat->id,
                    'user_id'       => $user->id,
                    'text'          => 'أُرجع التقرير. سبب الإرجاع: '.$reason,
                    'stage_at_time' => $r->stage,
                    'is_system'     => true,
                    'sent_at'       => now(),
                ]);
                DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);
            }

            $this->audit($user->id, "إرجاع التقرير {$r->reference_no} إلى «{$to}»: {$reason}");
            $notifier->hqReturned((int) $r->id, (string) $r->reference_no, $to, (string) $r->site_code, null, $reason, $type);
        });

        return response()->json(['id' => $r->id, 'stage' => $to]);
    }

    // ---------------------------------------------------------------

    /** التقرير في مرحلة المستخدم، وإلا 404 أو 422 */
    private function mine(Request $request, string $type, int $id): object
    {
        $r = DB::table(self::TABLES[$type])->where('id', $id)->where('is_archived', false)->first();
        abort_if(! $r, 404);

        if ((InboxController::STAGE[$request->user()->role] ?? null) !== $r->stage) {
            abort(response()->json(['message' => __('hseq.not_in_review')], 422));
        }

        return $r;
    }

    private function transition(string $type, int $id, string $from, string $to, int $userId, ?string $note = null): void
    {
        DB::table('stage_transitions')->insert([
            'subject_type' => $type,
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