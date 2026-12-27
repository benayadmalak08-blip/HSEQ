<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Throwable;

/**
 * إجراءات الحقل لأخصائي التقارير – الحقل:
 * UC-49 / FR-40: عرض إجراءات البلاغات المعتمدة لحقله وحالة كل منها.
 * UC-14 / FR-41، FR-42، FR-133: تأكيد التنفيذ برسالة وصورة إثبات (+ سبب التأخير).
 */
class ActionsController extends Controller
{
    /** البلاغات المعتمدة: «قيد التنفيذ» للعمل، و«مغلق» للاطلاع */
    private const APPROVED = ['InExecution', 'Closed'];

    /** إجراء يقدر الأخصائي يؤكده: لسه ما تبعتش، أو أرجعه المدير */
    private const OPEN = ['NotSubmitted', 'ReturnedToSpecialist'];

    private const STATUSES = ['NotSubmitted', 'AwaitingManagerClose', 'ReturnedToSpecialist', 'Closed'];

    // GET /actions?status=...&late=1
    public function index(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;
        $status = (string) $request->query('status', '');
        $today = now()->toDateString();
        // التأكيد للأخصائي فقط (UC-14)؛ المنسق يطّلع (الرئيسية: الإجراءات المتأخرة)
        $canConfirm = $request->user()->role === 'SiteReportsSpecialist';

        $rows = DB::table('case_actions as a')
            ->join('cases as c', 'c.id', '=', 'a.case_id')
            ->join('departments as d', 'd.id', '=', 'a.department_id')
            ->where('c.site_code', $site)
            ->whereIn('c.stage', self::APPROVED)
            ->orderByRaw("FIELD(a.closure_stage, 'ReturnedToSpecialist', 'NotSubmitted', 'AwaitingManagerClose', 'Closed')")
            ->orderBy('a.due_date')
            ->get([
                'a.id', 'a.case_id', 'c.reference_no', 'c.case_type_code', 'c.stage as case_stage',
                'a.description', 'a.type', 'd.name as department', 'a.due_date',
                'a.closure_stage', 'a.return_reason', 'a.manager_message', 'a.proof_photo_path', 'a.closed_at',
            ])
            ->map(function ($a) use ($today, $canConfirm) {
                $a->due_date = substr((string) $a->due_date, 0, 10);
                $a->is_late = in_array($a->closure_stage, self::OPEN, true) && $a->due_date < $today;
                $a->can_confirm = $canConfirm && in_array($a->closure_stage, self::OPEN, true) && $a->case_stage === 'InExecution';

                return $a;
            });

        // العدد قبل الفلترة (لأرقام الفلاتر)
        $counts = $rows->countBy('closure_stage');
        $lateCount = $rows->where('is_late', true)->count();

        // الفلترة حسب الحالة، أو المتأخر فقط
        $items = $rows
            ->when(in_array($status, self::STATUSES, true), fn ($r) => $r->where('closure_stage', $status))
            ->when($request->boolean('late'), fn ($r) => $r->where('is_late', true))
            ->values();

        return response()->json([
            'items'  => $items,
            'counts' => $counts,
            'late'   => $lateCount,
        ]);
    }

    // POST /actions/{id}/confirm  (multipart: message, photo, late_reason)
    public function confirm(Request $request, int $id, CaseNotifier $notifier): JsonResponse
    {
        $user = $request->user();

        $a = DB::table('case_actions as a')
            ->join('cases as c', 'c.id', '=', 'a.case_id')
            ->where('a.id', $id)
            ->where('c.site_code', $user->site_code)   // من حقل الأخصائي فقط
            ->first(['a.*', 'c.reference_no', 'c.stage as case_stage', 'c.site_code']);

        abort_if(! $a, 404);

        // الشرط المسبق: البلاغ «معتمد – قيد التنفيذ»، والإجراء مفتوح
        if ($a->case_stage !== 'InExecution' || ! in_array($a->closure_stage, self::OPEN, true)) {
            return response()->json(['message' => __('hseq.action_not_open')], 422);
        }

        $late = substr((string) $a->due_date, 0, 10) < now()->toDateString();

        $data = $request->validate([
            'message'     => ['required', 'string', 'max:2000'],
            'photo'       => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],   // FR-41: لا تأكيد دون صورة
            'late_reason' => [$late ? 'required' : 'nullable', 'string', 'max:2000'],    // FR-133
        ]);

        $path = $request->file('photo')->store("actions/{$a->id}", 'public');

        try {
            DB::transaction(function () use ($a, $user, $data, $path, $late, $notifier) {
                DB::table('case_actions')->where('id', $a->id)->update([
                    'closure_stage'    => 'AwaitingManagerClose',   // FR-42
                    'manager_message'  => trim($data['message']),
                    'proof_photo_path' => $path,
                    'late_reason'      => $late ? trim($data['late_reason']) : null,
                    'return_reason'    => null,
                    'updated_at'       => now(),
                ]);

                // المسار: البلاغ يبقى «قيد التنفيذ»، والملاحظة تقول شن صار
                $note = "تأكيد تنفيذ الإجراء: {$a->description}";
                if ($late) {
                    $note .= ' — سبب التأخير: '.trim($data['late_reason']);
                }
                DB::table('stage_transitions')->insert([
                    'subject_type' => 'case',
                    'subject_id'   => $a->case_id,
                    'from_stage'   => 'InExecution',
                    'to_stage'     => 'InExecution',
                    'user_id'      => $user->id,
                    'note'         => $note,
                    'is_automatic' => false,
                    'at'           => now(),
                ]);

                // المحادثة: رسالة الأخصائي للمدير
                $find = fn () => DB::table('chats')
                    ->where('subject_type', 'case')->where('subject_id', $a->case_id)->first();
                if (! $chat = $find()) {
                    DB::table('chats')->insertOrIgnore([
                        'subject_type' => 'case',
                        'subject_id'   => $a->case_id,
                        'opened_at'    => now(),
                        'created_at'   => now(),
                        'updated_at'   => now(),
                    ]);
                    $chat = $find();
                }
                DB::table('messages')->insert([
                    'chat_id'       => $chat->id,
                    'user_id'       => $user->id,
                    'text'          => "تم تنفيذ الإجراء «{$a->description}»: ".trim($data['message']),
                    'stage_at_time' => 'InExecution',
                    'is_system'     => false,
                    'sent_at'       => now(),
                ]);
                DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);

                DB::table('audit_logs')->insert([
                    'user_id'      => $user->id,
                    'description'  => "تأكيد تنفيذ إجراء في البلاغ {$a->reference_no}",
                    'is_automatic' => false,
                    'at'           => now(),
                ]);

                $notifier->confirmedAction((int) $a->case_id, (string) $a->reference_no);   // FR-42
            });
        } catch (Throwable $e) {
            Storage::disk('public')->delete($path);
            throw $e;
        }

        return response()->json(['id' => $a->id, 'closure_stage' => 'AwaitingManagerClose']);
    }
}