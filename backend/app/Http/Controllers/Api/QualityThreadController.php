<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\CaseNotifier;
use App\Support\QualityFlow;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * «المسار» للتدقيق ولحالة عدم المطابقة، و«المحادثة» لحالة عدم المطابقة فقط
 * (التدقيق بلا محادثة). نفس شكل ردود ThreadController حتى يعرضها التطبيق بنفس الشاشات.
 *
 * من يفتح العنصر: منسق HSEQ – الحقل (حقله فقط)، ومنسق الجودة ومدير الإدارة (كل الحقول).
 * الكتابة في محادثة الحالة (BR-22): منسق HSEQ – الحقل، وصاحب المرحلة الحالية،
 * ومنسق الجودة طوال «معتمد – قيد التنفيذ». وتصير للقراءة فقط بعد الإغلاق (FR-80).
 */
class QualityThreadController extends Controller
{
    // GET /quality/{type}/{id}/path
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
            'holder_role' => QualityFlow::holder($row->stage),
            'created_at'  => $row->created_at,
            'items'       => $items,
        ]);
    }

    // GET /quality/nonconformity/{id}/messages
    public function messages(Request $request, string $type, int $id): JsonResponse
    {
        $row = $this->subject($request, $type, $id);
        $user = $request->user();
        $chat = DB::table('chats')->where('subject_type', $type)->where('subject_id', $id)->first();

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
            'holder_role' => QualityFlow::holder($row->stage),
            'write_block' => $this->writeBlock($row, $user, (bool) $chat),
            'messages'    => $messages,
        ]);
    }

    // POST /quality/nonconformity/{id}/messages {text}
    public function send(Request $request, string $type, int $id, CaseNotifier $notifier): JsonResponse
    {
        $row = $this->subject($request, $type, $id);
        $user = $request->user();
        $data = $request->validate(['text' => ['required', 'string', 'max:2000']]);

        if ($this->writeBlock($row, $user, true) !== null) {
            return response()->json(['message' => __('hseq.chat_forbidden')], 403);
        }

        DB::transaction(function () use ($row, $user, $data, $type, $notifier) {
            $chat = QualityFlow::openChat($row->id);
            DB::table('messages')->insert([
                'chat_id'       => $chat->id,
                'user_id'       => $user->id,
                'text'          => trim($data['text']),
                'stage_at_time' => $row->stage,
                'is_system'     => false,
                'sent_at'       => now(),
            ]);
            DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);

            // FR-81: الطرف الآخر. من الحقل ← صاحب المرحلة (أو منسق الجودة في التنفيذ)، ومن الإدارة ← منسق الحقل
            if ($user->role === 'SiteHSEQCoordinator') {
                $to = $row->stage === 'InExecution' || $row->stage === 'SiteCoordinator'
                    ? 'QualityCoordinator'
                    : QualityFlow::holder($row->stage);
                $notifier->newMessage($type, $row->id, (string) $row->reference_no, $to);
            } else {
                $notifier->newSiteMessage($type, $row->id, (string) $row->reference_no, $row->site_code);
            }
        });

        return $this->messages($request, $type, $id);
    }

    // ---------------------------------------------------------------

    private function subject(Request $request, string $type, int $id): object
    {
        abort_unless(isset(QualityFlow::TABLES[$type]), 404);
        $user = $request->user();

        $q = $type === 'audit'
            ? DB::table('audits as a')->where('a.id', $id)->select('a.*')
            : DB::table('nonconformities as n')->join('audits as a', 'a.id', '=', 'n.audit_id')
                ->where('n.id', $id)->select('n.*', 'a.site_code');

        // منسق الحقل: حقله فقط
        if ($user->role === 'SiteHSEQCoordinator') {
            $q->where('a.site_code', $user->site_code);
        }

        $row = $q->first();
        abort_if(! $row, 404);

        return $row;
    }

    /** null = يكتب | not_open | closed | role */
    private function writeBlock(object $row, object $user, bool $open): ?string
    {
        if (! $open || ! isset($row->audit_id)) {
            return 'not_open';     // التدقيق بلا محادثة
        }
        if ($row->stage === 'Closed') {
            return 'closed';
        }

        $writers = ['SiteHSEQCoordinator'];
        if ($holder = QualityFlow::holder($row->stage)) {
            $writers[] = $holder;
        }
        if ($row->stage === 'InExecution') {
            $writers[] = 'QualityCoordinator';
        }

        return in_array($user->role, $writers, true) ? null : 'role';
    }
}