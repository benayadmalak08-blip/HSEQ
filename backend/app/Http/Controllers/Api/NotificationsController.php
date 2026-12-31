<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\StageHolder;
use App\Support\TableRow;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * إشعارات المستخدم (الجرس في تطبيق الهاتف ولوحة الويب) — UC-28، FR-82 إلى FR-85
 *
 * لكل إشعار حالتان مستقلتان:
 * - is_read: اطّلع عليه.
 * - is_done: انتهى المطلوب منه. الإشعار الذي يطلب تصرّفًا (needs_action) يبقى
 *   «يحتاج تصرفك» ما دام العنصر في مرحلة المستلم، ويصير «تم» عند خروجه منها.
 *   والإشعار للاطلاع فقط يصير «تم» بمجرد قراءته.
 * pending = عدد ما لم يتم (رقم الجرس).
 */
class NotificationsController extends Controller
{
    // GET /notifications?page=: الأحدث أولًا، 30 في كل صفحة
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();

        $page = $this->query($user)
            ->orderByDesc('n.id')
            ->paginate(30);

        $items = collect($page->items())->map(fn ($n) => $this->present($n, $user->role));

        return response()->json($this->counts($user) + [
            'items'     => $items,
            'next_page' => $page->hasMorePages() ? $page->currentPage() + 1 : null,
        ]);
    }

    // العدد فقط: طلب خفيف للجرس
    public function unreadCount(Request $request): JsonResponse
    {
        return response()->json($this->counts($request->user()));
    }

    // تعليم إشعار واحد كمقروء (إشعارات المستخدم نفسه فقط)
    public function markRead(Request $request, int $id): JsonResponse
    {
        $user = $request->user();

        DB::table('notifications')
            ->where('id', $id)
            ->where('user_id', $user->id)
            ->update(['is_read' => true, 'updated_at' => now()]);

        return response()->json($this->counts($user));
    }

    // تعليم الكل كمقروء (UC-28 خطوة 3: يُستدعى عند فتح شاشة الإشعارات)
    public function markAllRead(Request $request): JsonResponse
    {
        $user = $request->user();

        DB::table('notifications')
            ->where('user_id', $user->id)
            ->where('is_read', false)
            ->update(['is_read' => true, 'updated_at' => now()]);

        return response()->json($this->counts($user));
    }

    // ---------------------------------------------------------------

    /** إشعارات المستخدم مع مرحلة العنصر الحالية ورقمه، وهل خرج من مرحلة المستلم بعد الإشعار */
    private function query(object $user)
    {
        $hasFlag = TableRow::has('notifications', 'needs_action');
        $stages = StageHolder::stagesOf($user->role);

        // left_since = بعد وصول الإشعار، انتقل العنصر من مرحلة يملكها المستلم (يعني تصرّف فيه)
        $leftSince = DB::table('stage_transitions as t')
            ->selectRaw('1')
            ->whereColumn('t.subject_type', 'n.subject_type')
            ->whereColumn('t.subject_id', 'n.subject_id')
            ->whereColumn('t.at', '>=', 'n.created_at')
            ->whereIn('t.from_stage', $stages ?: ['-'])
            ->limit(1);

        return DB::table('notifications as n')
            ->leftJoin('cases as c', fn ($j) => $j->on('c.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'case'))
            ->leftJoin('weekly_reports as w', fn ($j) => $j->on('w.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'weekly_report'))
            ->leftJoin('monthly_reports as m', fn ($j) => $j->on('m.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'monthly_report'))
            ->leftJoin('audits as au', fn ($j) => $j->on('au.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'audit'))
            ->leftJoin('nonconformities as nc', fn ($j) => $j->on('nc.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'nonconformity'))
            ->leftJoin('consolidated_weeklies as cw', fn ($j) => $j->on('cw.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'consolidated_weekly'))
                        ->leftJoin('consolidated_monthlies as cm', fn ($j) => $j->on('cm.id', '=', 'n.subject_id')->where('n.subject_type', '=', 'consolidated_monthly'))
            ->where('n.user_id', $user->id)
            ->select('n.id', 'n.category', 'n.text', 'n.is_read', 'n.created_at', 'n.subject_type', 'n.subject_id')
            ->selectRaw($hasFlag ? 'n.needs_action' : '0 as needs_action')
            ->selectRaw('COALESCE(c.reference_no, w.reference_no, m.reference_no, au.reference_no, nc.reference_no, cw.reference_no, cm.reference_no as reference_no ')
            ->selectRaw('COALESCE(c.stage, w.stage, m.stage, au.stage, nc.stage,cw.stage, cm.stage) as stage')
            ->selectSub($leftSince, 'left_since');
    }

    /** هل انتهى المطلوب من الإشعار؟ */
    private function done(object $n, ?string $role): bool
    {
        if (! $n->needs_action) {
            return (bool) $n->is_read;                  // للاطلاع: يكفي أن يُقرأ
        }

        // يطلب تصرّفًا: تم إذا تصرّف فيه المستلم بعد الإشعار، أو لم يعد العنصر عنده
        return (bool) $n->left_since || ! StageHolder::holds($role, $n->stage, $n->subject_type);
    }

    private function present(object $n, ?string $role): array
    {
        return [
            'id'           => $n->id,
            'category'     => $n->category,
            'text'         => $n->text,
            'is_read'      => (bool) $n->is_read,
            'needs_action' => (bool) $n->needs_action,
            'is_done'      => $this->done($n, $role),
            'created_at'   => $n->created_at,
            'subject_type' => $n->subject_type,
            'subject_id'   => $n->subject_id,
            'reference_no' => $n->reference_no,
            'stage'        => $n->stage,
        ];
    }

    /** unread = غير المقروء (كما كان) · pending = ما يحتاج تصرفًا أو لم يُقرأ (رقم الجرس) · done = ما تم */
    private function counts(object $user): array
    {
        $rows = $this->query($user)->get();
        $done = $rows->filter(fn ($n) => $this->done($n, $user->role))->count();

        return [
            'unread'  => $rows->where('is_read', false)->count(),
            'pending' => $rows->count() - $done,
            'done'    => $done,
        ];
    }
}