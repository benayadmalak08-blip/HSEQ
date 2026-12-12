<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/// إشعارات المستخدم (الجرس في تطبيق الهاتف ولوحة الويب)
class NotificationsController extends Controller
{
    // القائمة: الأحدث أولًا، 30 في كل صفحة، مع رقم البلاغ إن كان الإشعار عن بلاغ
    public function index(Request $request): JsonResponse
    {
        $uid = $request->user()->id;

        $page = DB::table('notifications as n')
            ->leftJoin('cases as c', function ($j) {
                $j->on('c.id', '=', 'n.subject_id')
                  ->where('n.subject_type', '=', 'case');
            })
            ->where('n.user_id', $uid)
            ->orderByDesc('n.id')
            ->select(
                'n.id', 'n.category', 'n.text', 'n.is_read', 'n.created_at',
                'n.subject_type', 'n.subject_id', 'c.reference_no', 'c.stage'
            )
            ->paginate(30);

        return response()->json([
            'unread'    => $this->unread($uid),
            'items'     => $page->items(),
            'next_page' => $page->hasMorePages() ? $page->currentPage() + 1 : null,
        ]);
    }

    // العدد فقط: طلب خفيف للجرس
    public function unreadCount(Request $request): JsonResponse
    {
        return response()->json(['unread' => $this->unread($request->user()->id)]);
    }

    // تعليم إشعار واحد كمقروء (إشعارات المستخدم نفسه فقط)
    public function markRead(Request $request, int $id): JsonResponse
    {
        $uid = $request->user()->id;

        DB::table('notifications')
            ->where('id', $id)
            ->where('user_id', $uid)
            ->update(['is_read' => true, 'updated_at' => now()]);

        return response()->json(['unread' => $this->unread($uid)]);
    }

    // تعليم الكل كمقروء
    public function markAllRead(Request $request): JsonResponse
    {
        $uid = $request->user()->id;

        DB::table('notifications')
            ->where('user_id', $uid)
            ->where('is_read', false)
            ->update(['is_read' => true, 'updated_at' => now()]);

        return response()->json(['unread' => 0]);
    }

    private function unread(int $uid): int
    {
        return DB::table('notifications')
            ->where('user_id', $uid)
            ->where('is_read', false)
            ->count();
    }
}