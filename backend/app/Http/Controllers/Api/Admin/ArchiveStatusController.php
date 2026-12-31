<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Support\YearArchive;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * UC-60 / FR-127: متابعة الأرشفة السنوية (مدير النظام) — للعرض بس، ما يتغيّر شيء.
 * GET /admin/archiving
 *
 * - موعد الأرشفة القادمة: 1 يناير الساعة 00:10 (الجدولة في routes/console.php).
 * - نتيجة آخر أرشفة: التاريخ وعدد العناصر المنقولة لكل نوع، وسجل الأرشفات السابقة.
 * - 2أ: لو ما صارتش أرشفة بعد ← last = null.
 * - زيادة للتوضيح: كم عنصر مغلق هالسنة ينتظر الأرشفة القادمة.
 */
class ArchiveStatusController extends Controller
{
    public function __invoke(): JsonResponse
    {
        $now = CarbonImmutable::now();
        $next = CarbonImmutable::create($now->year + 1, 1, 1, 0, 10);

        $runs = Schema::hasTable('archive_runs')
            ? DB::table('archive_runs')->orderByDesc('ran_at')->limit(10)->get()
                ->map(fn ($r) => [
                    'year' => (int) $r->year,
                    'ran_at' => $r->ran_at,
                    'automatic' => (bool) $r->is_automatic,
                    'cases' => (int) $r->cases,
                    'weekly_reports' => (int) $r->weekly_reports,
                    'monthly_reports' => (int) $r->monthly_reports,
                    'total' => (int) $r->total,
                ])->all()
            : [];

        // أرشفة قديمة قبل جدول archive_runs: نقراو التاريخ والعدد من سجل التدقيق
        if (! $runs) {
            $log = DB::table('audit_logs')->where('description', 'like', 'الأرشفة السنوية:%')->orderByDesc('at')->first();
            if ($log && preg_match('/نُقل (\d+) .*سنة (\d{4})/u', $log->description, $m)) {
                $runs[] = ['year' => (int) $m[2], 'ran_at' => $log->at, 'automatic' => true,
                    'cases' => null, 'weekly_reports' => null, 'monthly_reports' => null, 'total' => (int) $m[1]];
            }
        }

        // المنتظر: المغلق في السنة الحالية (يتأرشف يوم 1 يناير الجاي)
        $waiting = array_map('count', YearArchive::candidates($now->year));

        return response()->json([
            'next_run' => $next->toIso8601String(),
            'days_left' => (int) $now->startOfDay()->diffInDays($next->startOfDay()),
            'next_year' => $now->year,
            'waiting' => $waiting + ['total' => array_sum($waiting)],
            'last' => $runs[0] ?? null,
            'history' => $runs,
        ]);
    }
}