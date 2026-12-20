<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/// أرقام الرئيسية للأخصائي: بلاغاته حسب المرحلة والنوع،
/// وعددها حسب تاريخ الحدث في آخر 7 أو 30 أو 90 يومًا
class MyCasesStatsController extends Controller
{
    // مراحل المراجعة والاعتماد (SRS: تعريف «مراحل المسار»)
    private const REVIEW = ['SiteReview', 'HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval'];

    private const TYPES = ['UA', 'UC', 'NM', 'INC'];

    public function __invoke(Request $request): JsonResponse
    {
        $range = (int) $request->query('range', 30);
        if (! in_array($range, [7, 30, 90], true)) {
            $range = 30;
        }
        $uid = $request->user()->id;

        // حسب المرحلة
        $stages = DB::table('cases')
            ->where('created_by', $uid)
            ->select('stage', DB::raw('COUNT(*) as c'))
            ->groupBy('stage')
            ->pluck('c', 'stage');

        $inReview = 0;
        foreach (self::REVIEW as $s) {
            $inReview += (int) ($stages[$s] ?? 0);
        }

        // حسب النوع
        $types = DB::table('cases')
            ->where('created_by', $uid)
            ->select('case_type_code', DB::raw('COUNT(*) as c'))
            ->groupBy('case_type_code')
            ->pluck('c', 'case_type_code');

        $byType = [];
        foreach (self::TYPES as $t) {
            $byType[$t] = (int) ($types[$t] ?? 0);
        }

        // الرسم: أيام، أو أسابيع لفترة 90 يومًا (13 أسبوعًا)
        $weekly = $range === 90;
        $step = $weekly ? 7 : 1;
        $buckets = $weekly ? 13 : $range;
        $today = CarbonImmutable::now('Africa/Tripoli')->startOfDay();
        $from = $today->subDays($buckets * $step - 1);

        $daily = DB::table('cases')
            ->where('created_by', $uid)
            ->whereDate('event_date', '>=', $from->toDateString())
            ->whereDate('event_date', '<=', $today->toDateString())
            ->select(DB::raw('DATE(event_date) as d'), DB::raw('COUNT(*) as c'))
            ->groupBy('d')
            ->pluck('c', 'd');

        $series = [];
        for ($i = 0; $i < $buckets; $i++) {
            $start = $from->addDays($i * $step);
            $count = 0;
            for ($k = 0; $k < $step; $k++) {
                $count += (int) ($daily[$start->addDays($k)->toDateString()] ?? 0);
            }
            $series[] = ['date' => $start->toDateString(), 'count' => $count];
        }

        return response()->json([
            'range' => $range,
            'total' => (int) $stages->sum(),
            'in_review' => $inReview,
            'in_execution' => (int) ($stages['InExecution'] ?? 0),
            'closed' => (int) ($stages['Closed'] ?? 0),
            'by_type' => $byType,
            'bucket' => $weekly ? 'week' : 'day',
            'series' => $series,
        ]);
    }
}