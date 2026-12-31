<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\StageHolder;
use App\Support\WeeklyFigures as WF;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * «المسار» لعنصر في الإدارة (FR-38): كل انتقال بين المراحل، ومن عنده الآن.
 * نفس شكل رد مسار التطبيق (/threads/{type}/{id}/path)، لكن لأي حقل وبعد الوصول إلى الإدارة.
 *
 * «المحادثة» (FR-76 إلى FR-81، BR-22):
 * - البلاغ: يكتب من الإدارة صاحب المرحلة الحالية فقط، ومنسق الإدارة في «معتمد – قيد التنفيذ».
 *   أخصائي التقارير – الإدارة يكتب بعد ما يستلم البلاغ (FR-34).
 * - التقريران الأسبوعي والشهري: يكتب من الإدارة أخصائي التقارير – الإدارة فقط.
 * - الباقون يقرؤون فقط، ولا تُعدَّل الرسائل ولا تُحذف (FR-79)، وتُقفل بعد الإغلاق (FR-80).
 */
class CaseThreadController extends Controller
{
    private const TABLES = [
        'case'           => 'cases',
        'weekly_report'  => 'weekly_reports',
        'monthly_report' => 'monthly_reports',
    ];

    // GET /hq/threads/{type}/{id}/path
    public function path(string $type, int $id): JsonResponse
    {
        $row = $this->subject($type, $id);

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
            'holder_role' => StageHolder::HOLDER[$row->stage] ?? null,
            'created_at'  => $row->created_at,
            'items'       => $items,
        ]);
    }

    // GET /hq/threads/{type}/{id}/messages: رسائل المحادثة بترتيبها (FR-78)
    public function messages(Request $request, string $type, int $id): JsonResponse
    {
        $row = $this->subject($type, $id);
        $user = $request->user();
        $chat = $this->chat($type, $row);

        $messages = DB::table('messages as m')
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
            ]);

        return response()->json([
            'stage'       => $row->stage,
            'holder_role' => StageHolder::HOLDER[$row->stage] ?? null,
            'write_block' => $this->writeBlock($type, $row, $user),   // null = يكتب
            'messages'    => $messages,
        ]);
    }

    // POST /hq/threads/{type}/{id}/messages {text}: رسالة جديدة
    public function send(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->subject($type, $id);
        $user = $request->user();
        $data = $request->validate(['text' => ['required', 'string', 'max:2000']]);
        $text = trim($data['text']);

        if ($text === '' || $this->writeBlock($type, $row, $user) !== null) {
            return response()->json(['message' => __('hseq.chat_forbidden')], 403);
        }

        $chat = $this->chat($type, $row);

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

            // FR-81: إشعار الطرف الآخر في الحقل
            $notifier->hqMessage($type, (int) $row->id, (string) $row->reference_no, (string) $row->site_code, (int) $row->created_by);
        });

        return $this->messages($request, $type, $id);
    }

    /** العنصر بعد وصوله إلى الإدارة، وإلا 404 */
    private function subject(string $type, int $id): object
    {
        abort_unless(isset(self::TABLES[$type]), 404);

        $row = DB::table(self::TABLES[$type])
            ->where('id', $id)
            ->whereIn('stage', WF::AT_HQ)
            ->first();

        abort_if(! $row, 404);

        return $row;
    }

    /** محادثة العنصر، وتُفتح تلقائيًا لو ما انفتحتش (FR-76: تُفتح عند الوصول إلى الإدارة) */
    private function chat(string $type, object $row): object
    {
        $find = fn () => DB::table('chats')->where('subject_type', $type)->where('subject_id', $row->id)->first();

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
     * closed: أُغلق | role: دوره يقرأ فقط في المرحلة هذي | claim: لازم يستلم البلاغ أولًا
     */
    private function writeBlock(string $type, object $row, object $user): ?string
    {
        if ($row->stage === 'Closed') {
            return 'closed';
        }

        if ($type !== 'case') {
            return $user->role === 'HQReportsSpecialist' ? null : 'role';
        }

        if ((StageHolder::HOLDER[$row->stage] ?? null) !== $user->role) {
            return 'role';
        }
        if ($user->role === 'HQReportsSpecialist' && (int) $row->claimed_by !== (int) $user->id) {
            return 'claim';
        }

        return null;
    }
}