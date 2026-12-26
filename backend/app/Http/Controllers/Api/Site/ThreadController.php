<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * «المسار» و«المحادثة» لعنصر من الحقل: بلاغ أو تقرير أسبوعي
 * (FR-76 إلى FR-81، BR-22، وتعريف «المحادثة» في الـ SRS).
 *
 * المحادثة:
 * - تُفتح تلقائيًا عند وصول العنصر إلى الإدارة الرئيسية (FR-76)، ولا محادثة قبل ذلك.
 * - البلاغ: يكتب فيها من الحقل أخصائي التقارير – الحقل ومنسق HSEQ – الحقل.
 * - التقارير الدورية: يكتب فيها من الحقل أخصائي التقارير – الحقل فقط، ويطّلع الباقون.
 * - لا تُعدَّل الرسائل ولا تُحذف (FR-79)، وتتحول للقراءة فقط بعد الإغلاق (FR-80).
 */
class ThreadController extends Controller
{
    /** أنواع العناصر وجداولها */
    private const TABLES = [
        'case'          => 'cases',
        'weekly_report' => 'weekly_reports',
                'monthly_report' => 'monthly_reports',
    ];

    /** المراحل التي يكون فيها العنصر قد وصل إلى الإدارة */
    private const AT_HQ = ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'InExecution', 'Closed'];

    /** من عنده العنصر في كل مرحلة (مسار الصلاحيات) */
    private const HOLDER = [
        'Draft'           => 'SiteReportsSpecialist',
        'SiteReview'      => 'SiteHSEQCoordinator',
        'HQReview'        => 'HQReportsSpecialist',
        'HQConfirm'       => 'HQCoordinator',
        'MonitorApproval' => 'Monitor',
        'ManagerApproval' => 'DepartmentManager',
        'InExecution'     => 'HQCoordinator',   // منسق الإدارة طوال مرحلة تنفيذ الإجراءات
        'Closed'          => null,
    ];

    // GET /threads/{type}/{id}/path: مراحل العنصر بالترتيب، ومن عنده الآن
    public function path(Request $request, string $type, int $id): JsonResponse
    {
        $row = $this->subject($request, $type, $id);

        $items = DB::table('stage_transitions as t')
            ->leftJoin('users as u', 'u.id', '=', 't.user_id')
            ->where('t.subject_type', $type)
            ->where('t.subject_id', $id)
            ->orderBy('t.at')
            ->orderBy('t.id')
            ->get(['t.from_stage', 't.to_stage', 't.note', 't.is_automatic', 't.at', 'u.name', 'u.role'])
            ->map(fn ($t) => [
                'from_stage'   => $t->from_stage,
                'to_stage'     => $t->to_stage,
                'note'         => $t->note,
                'is_automatic' => (bool) $t->is_automatic,
                'at'           => $t->at,
                'user'         => $t->name ? ['name' => $t->name, 'role' => $t->role] : null,
            ]);

        return response()->json([
            'stage'       => $row->stage,
            'holder_role' => self::HOLDER[$row->stage] ?? null,
            'created_at'  => $row->created_at,
            'items'       => $items,
        ]);
    }

    // GET /threads/{type}/{id}/messages: رسائل المحادثة بترتيبها (FR-78)
    public function messages(Request $request, string $type, int $id): JsonResponse
    {
        $row = $this->subject($request, $type, $id);
        $chat = $this->chat($type, $row);
        $user = $request->user();

        $messages = $chat
            ? DB::table('messages as m')
                ->leftJoin('users as u', 'u.id', '=', 'm.user_id')
                ->where('m.chat_id', $chat->id)
                ->orderBy('m.sent_at')
                ->orderBy('m.id')
                ->get(['m.id', 'm.user_id', 'm.text', 'm.stage_at_time', 'm.is_system', 'm.sent_at', 'u.name', 'u.role'])
                ->map(fn ($m) => [
                    'id'            => $m->id,
                    'text'          => $m->text,
                    'stage_at_time' => $m->stage_at_time,
                    'is_system'     => (bool) $m->is_system,
                    'sent_at'       => $m->sent_at,
                    'mine'          => (int) $m->user_id === (int) $user->id,
                    'user'          => $m->name ? ['name' => $m->name, 'role' => $m->role] : null,
                ])
            : collect();

        return response()->json([
            'open'        => (bool) $chat,
            'stage'       => $row->stage,
            'holder_role' => self::HOLDER[$row->stage] ?? null,
            'write_block' => $this->writeBlock($type, $row, $user),  // null = يكتب
            'messages'    => $messages,
        ]);
    }

    // POST /threads/{type}/{id}/messages {text}: رسالة جديدة لا تُعدَّل ولا تُحذف
    public function send(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->subject($request, $type, $id);
        $user = $request->user();
        $data = $request->validate(['text' => ['required', 'string', 'max:2000']]);

        if ($this->writeBlock($type, $row, $user) !== null) {
            return response()->json(['message' => __('hseq.chat_forbidden')], 403);
        }

        $chat = $this->chat($type, $row);
        $text = trim($data['text']);

        DB::transaction(function () use ($chat, $user, $text, $row, $type, $notifier) {
            DB::table('messages')->insert([
                'chat_id'       => $chat->id,
                'user_id'       => $user->id,
                'text'          => $text,
                'stage_at_time' => $row->stage,
                'is_system'     => false,
                'sent_at'       => now(),
            ]);
            DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);

            // FR-81: إشعار الطرف الآخر = من عنده العنصر الآن في الإدارة
            $role = $type === 'case'
                ? (self::HOLDER[$row->stage] ?? null)
                : 'HQReportsSpecialist';   // التقارير الدورية: أخصائي التقارير – الإدارة
            if ($role) {
                $notifier->newMessage($type, $row->id, (string) $row->reference_no, $role);
            }
        });

        return $this->messages($request, $type, $id);
    }

    // ---------------------------------------------------------------

    /** العنصر من حقل المستخدم، وإلا 404 */
    private function subject(Request $request, string $type, int $id): object
    {
        abort_unless(isset(self::TABLES[$type]), 404);

        $row = DB::table(self::TABLES[$type])
            ->where('id', $id)
            ->where('site_code', $request->user()->site_code)
            ->first();

        abort_if(! $row, 404);

        return $row;
    }

    /**
     * محادثة العنصر. تُفتح تلقائيًا أول مرة يُطلب فيها العنصر بعد وصوله إلى الإدارة (FR-76).
     * null = لم يصل إلى الإدارة بعد.
     */
    private function chat(string $type, object $row): ?object
    {
        if (! in_array($row->stage, self::AT_HQ, true)) {
            return null;
        }

        $find = fn () => DB::table('chats')
            ->where('subject_type', $type)
            ->where('subject_id', $row->id)
            ->first();

        if (! $chat = $find()) {
            DB::table('chats')->insertOrIgnore([
                'subject_type' => $type,
                'subject_id'   => $row->id,
                'opened_at'    => now(),
                'created_at'   => now(),
                'updated_at'   => now(),
            ]);
            $chat = $find();
        }

        return $chat;
    }

    /**
     * لماذا لا يكتب المستخدم (BR-22). null = يكتب.
     * not_open: لم يصل إلى الإدارة | closed: أُغلق | role: دوره يقرأ فقط
     */
    private function writeBlock(string $type, object $row, object $user): ?string
    {
        if (! in_array($row->stage, self::AT_HQ, true)) {
            return 'not_open';
        }
        if ($row->stage === 'Closed') {
            return 'closed';
        }

        $writers = $type === 'case'
            ? ['SiteReportsSpecialist', 'SiteHSEQCoordinator']
            : ['SiteReportsSpecialist'];   // التقارير الدورية

        return in_array($user->role, $writers, true) ? null : 'role';
    }
}