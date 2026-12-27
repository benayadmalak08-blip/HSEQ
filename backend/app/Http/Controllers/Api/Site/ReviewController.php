<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\MonthlyFigures as MF;
use App\Support\RiskLevel;
use App\Support\WeeklyFigures as WF;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * مراجعة منسق HSEQ – الحقل:
 * - GET  /review/pending                 ما ينتظر مراجعته من حقله (بلاغات وتقارير)
 * - POST /review/{type}/{id}/forward     UC-09: الإرسال إلى الإدارة (FR-29، FR-52، FR-133)
 * - POST /review/{type}/{id}/return      UC-12: الإرجاع للأخصائي بسبب مكتوب (FR-30، FR-36، FR-37)
 */
class ReviewController extends Controller
{
    private const TABLES = [
        'case'           => 'cases',
        'weekly_report'  => 'weekly_reports',
        'monthly_report' => 'monthly_reports',
    ];

    private const NAMES = [
        'case'           => 'البلاغ',
        'weekly_report'  => 'التقرير الأسبوعي',
        'monthly_report' => 'التقرير الشهري',
    ];

    // GET /review/pending: كل ما في «بانتظار مراجعة منسق الحقل» من حقله
    public function pending(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;

        // وقت وصوله للمنسق = آخر انتقال إلى SiteReview
        $arrived = fn (string $type, string $table) => DB::table('stage_transitions')
            ->selectRaw('MAX(`at`)')
            ->where('subject_type', $type)
            ->where('to_stage', 'SiteReview')
            ->whereColumn('subject_id', "{$table}.id");

        $cases = DB::table('cases')
            ->where('site_code', $site)->where('stage', 'SiteReview')
            ->select('id', 'reference_no', 'case_type_code', 'title', 'likelihood', 'severity', 'return_reason')
            ->addSelect(['arrived_at' => $arrived('case', 'cases')])
            ->get()
            ->map(function ($c) {
                $score = RiskLevel::score($c->likelihood, $c->severity);

                return [
                    'type'           => 'case',
                    'id'             => $c->id,
                    'reference_no'   => $c->reference_no,
                    'title'          => $c->title,
                    'case_type_code' => $c->case_type_code,
                    'risk_level'     => RiskLevel::level($score),
                    'arrived_at'     => $c->arrived_at,
                    'is_late'        => false,
                    'return_reason'  => $c->return_reason,   // مُرجَع من الإدارة
                ];
            });

        $weekly = DB::table('weekly_reports')
            ->where('site_code', $site)->where('stage', 'SiteReview')
            ->select('id', 'reference_no', 'period_from', 'period_to', 'return_reason')
            ->addSelect(['arrived_at' => $arrived('weekly_report', 'weekly_reports')])
            ->get()
            ->map(fn ($r) => [
                'type'         => 'weekly_report',
                'id'           => $r->id,
                'reference_no' => $r->reference_no,
                'title'        => substr((string) $r->period_from, 0, 10).' → '.substr((string) $r->period_to, 0, 10),
                'arrived_at'   => $r->arrived_at,
                'is_late'      => WF::isLate(CarbonImmutable::parse($r->period_from, WF::TZ)),
                'return_reason' => $r->return_reason,
            ]);

        $monthly = DB::table('monthly_reports')
            ->where('site_code', $site)->where('stage', 'SiteReview')
            ->select('id', 'reference_no', 'month', 'return_reason')
            ->addSelect(['arrived_at' => $arrived('monthly_report', 'monthly_reports')])
            ->get()
            ->map(fn ($r) => [
                'type'         => 'monthly_report',
                'id'           => $r->id,
                'reference_no' => $r->reference_no,
                'title'        => $r->month,
                'arrived_at'   => $r->arrived_at,
                'is_late'      => MF::isLate($r->month),
                'return_reason' => $r->return_reason,
            ]);

        $items = $cases->concat($weekly)->concat($monthly)
            ->sortByDesc('arrived_at')->values();

        return response()->json(['items' => $items]);
    }

    // POST /review/{type}/{id}/forward {late_reason?}: UC-09
    public function forward(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->inReview($request, $type, $id);
        $user = $request->user();

        // UC-09 مسار 3أ: التقرير متأخر عن موعده ← سبب التأخير (FR-133)
        $late = match ($type) {
            'weekly_report'  => WF::isLate(CarbonImmutable::parse($row->period_from, WF::TZ)),
            'monthly_report' => MF::isLate($row->month),
            default          => false,
        };
        $data = $request->validate(['late_reason' => ['nullable', 'string', 'max:2000']]);
        $reason = trim((string) ($data['late_reason'] ?? ''));
        if ($late && $reason === '') {
            throw ValidationException::withMessages(['late_reason' => __('hseq.late_reason_required')]);
        }

        $table = self::TABLES[$type];
        $ref = (string) $row->reference_no;

        DB::transaction(function () use ($type, $table, $row, $user, $late, $reason, $ref, $notifier) {
            $update = ['stage' => 'HQReview', 'return_reason' => null, 'updated_at' => now()];
            if ($type !== 'case') {
                $update['arrived_at_hq'] = now();   // وقت الوصول للإدارة (للتقارير)
                if ($late) {
                    $update['late_reason'] = $reason;
                }
            }
            DB::table($table)->where('id', $row->id)->update($update);

            DB::table('stage_transitions')->insert([
                'subject_type' => $type,
                'subject_id'   => $row->id,
                'from_stage'   => 'SiteReview',
                'to_stage'     => 'HQReview',
                'user_id'      => $user->id,
                'note'         => $late ? 'سبب التأخير: '.$reason : null,
                'is_automatic' => false,
                'at'           => now(),
            ]);

            // FR-29: فتح المحادثة عند الإرسال إلى الإدارة
            DB::table('chats')->insertOrIgnore([
                'subject_type' => $type,
                'subject_id'   => $row->id,
                'opened_at'    => now(),
                'created_at'   => now(),
                'updated_at'   => now(),
            ]);

            DB::table('audit_logs')->insert([
                'user_id'      => $user->id,
                'description'  => 'إرسال '.self::NAMES[$type]." {$ref} إلى الإدارة الرئيسية",
                'is_automatic' => false,
                'at'           => now(),
            ]);

            $notifier->forwarded($type, (int) $row->id, $ref, (string) $row->site_code);
        });

        return response()->json(['id' => $row->id, 'stage' => 'HQReview']);
    }

    // POST /review/{type}/{id}/return {reason}: UC-12 من منسق الحقل ← الأخصائي
    public function sendBack(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->inReview($request, $type, $id);
        $user = $request->user();

        // UC-12 مسار 3أ: السبب إلزامي
        $data = $request->validate(['reason' => ['required', 'string', 'max:2000']]);
        $reason = trim($data['reason']);
        if ($reason === '') {
            throw ValidationException::withMessages(['reason' => __('hseq.return_reason_required')]);
        }

        $table = self::TABLES[$type];
        $ref = (string) $row->reference_no;

        DB::transaction(function () use ($type, $table, $row, $user, $reason, $ref, $notifier) {
            // «مُرجَع» = مسودة ومعها سبب الإرجاع
            DB::table($table)->where('id', $row->id)->update([
                'stage'         => 'Draft',
                'return_reason' => $reason,
                'updated_at'    => now(),
            ]);

            DB::table('stage_transitions')->insert([
                'subject_type' => $type,
                'subject_id'   => $row->id,
                'from_stage'   => 'SiteReview',
                'to_stage'     => 'Draft',
                'user_id'      => $user->id,
                'note'         => 'سبب الإرجاع: '.$reason,
                'is_automatic' => false,
                'at'           => now(),
            ]);

            // المحادثة لم تُفتح بعد في الحقل، فلا رسالة فيها (UC-12 خطوة 5)

            DB::table('audit_logs')->insert([
                'user_id'      => $user->id,
                'description'  => 'إرجاع '.self::NAMES[$type]." {$ref} إلى أخصائي التقارير – الحقل",
                'is_automatic' => false,
                'at'           => now(),
            ]);

            // UC-12 مسار 4أ / FR-30: إشعار لهاتف صاحب المرحلة
            $notifier->returned($type, (int) $row->id, $ref, (int) $row->created_by, $reason);
        });

        return response()->json(['id' => $row->id, 'stage' => 'Draft']);
    }

    // ---------------------------------------------------------------

    /** العنصر من حقل المنسق وفي «بانتظار مراجعة منسق الحقل»، وإلا 404 أو 422 */
    private function inReview(Request $request, string $type, int $id): object
    {
        abort_unless(isset(self::TABLES[$type]), 404);

        $row = DB::table(self::TABLES[$type])
            ->where('id', $id)
            ->where('site_code', $request->user()->site_code)
            ->first();

        abort_if(! $row, 404);

        if ($row->stage !== 'SiteReview') {
            abort(response()->json(['message' => __('hseq.not_in_review')], 422));
        }

        return $row;
    }
}