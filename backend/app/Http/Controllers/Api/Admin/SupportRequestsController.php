<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Concerns\ManagesUsers;
use App\Http\Controllers\Controller;
use App\Mail\SupportReplyMail;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * طلبات المساعدة عند مدير النظام.
 * GET   /admin/support-requests?status=New|InProgress|Closed   ← القائمة مع بيانات الحساب
 * PATCH /admin/support-requests/{id}   { status, reply? }        ← تغيير الحالة والرد بالبريد
 *
 * الرد يمشي لبريد الحساب المسجّل بس. ولو الرقم الوظيفي مش مسجّل، يقدر يغيّر الحالة بدون رد.
 */
class SupportRequestsController extends Controller
{
    use ManagesUsers;

    public function index(Request $request): JsonResponse
    {
        $status = $request->query('status');

        $rows = DB::table('support_requests as s')
            ->leftJoin('users as u', 'u.id', '=', 's.user_id')
            ->leftJoin('users as r', 'r.id', '=', 's.replied_by')
            ->when(in_array($status, ['New', 'InProgress', 'Closed'], true), fn ($q) => $q->where('s.status', $status))
            ->orderByRaw("CASE s.status WHEN 'New' THEN 0 WHEN 'InProgress' THEN 1 ELSE 2 END")
            ->orderByDesc('s.created_at')
            ->limit(200)
            ->get([
                's.id', 's.reference_no', 's.employee_no', 's.category', 's.message', 's.status', 's.reply',
                's.replied_at', 's.created_at', 'r.name as replied_by',
                'u.id as user_id', 'u.name', 'u.email', 'u.role', 'u.site_code', 'u.is_active',
            ]);

        $counts = DB::table('support_requests')->selectRaw('status, COUNT(*) as n')->groupBy('status')->pluck('n', 'status');

        return response()->json([
            'requests' => $rows,
            'counts' => [
                'New' => (int) ($counts['New'] ?? 0),
                'InProgress' => (int) ($counts['InProgress'] ?? 0),
                'Closed' => (int) ($counts['Closed'] ?? 0),
            ],
        ]);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'in:New,InProgress,Closed'],
            'reply' => ['nullable', 'string', 'max:2000'],
        ]);
        $req = DB::table('support_requests')->where('id', $id)->first();
        if (! $req) {
            return response()->json(['message' => 'الطلب غير موجود.'], 404);
        }

        $reply = trim((string) ($data['reply'] ?? ''));
        $user = $req->user_id ? User::find($req->user_id) : null;
        if ($reply !== '' && ! $user?->email) {
            return response()->json(['message' => 'لا يوجد بريد مسجّل لهذا الرقم الوظيفي، فلا يمكن إرسال رد.'], 422);
        }

        $upd = ['status' => $data['status'], 'updated_at' => now()];
        $sent = null;
        if ($reply !== '') {
            $upd += ['reply' => $reply, 'replied_by' => $request->user()->id, 'replied_at' => now()];
            $sent = $this->sendMail($user->email, new SupportReplyMail($user, $req->reference_no, $reply));
        }
        DB::table('support_requests')->where('id', $id)->update($upd);

        $this->logAction($request->user()->id, "طلب المساعدة {$req->reference_no}: الحالة {$data['status']}".($reply !== '' ? '، مع رد بالبريد' : ''));

        return response()->json(['ok' => true, 'mail_sent' => $sent]);
    }
}