<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\MonthlyFigures as MF;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * التقارير الشهرية في الإدارة (القسم 3.1، FR-54، FR-69) — للقراءة فقط.
 * GET /hq/monthly?months=6
 * - جدول الحقول × الأشهر بحالة التقرير الشهري لكل حقل.
 * - وقائمة التقارير الشهرية اللي في مسار الإدارة الآن.
 *
 * حالات الخانة: approved معتمد، in_stage في مرحلة، site عند منسق الحقل،
 * late متأخر (فات يوم 5 من الشهر التالي)، not_sent لم يُرسَل.
 * ⚠️ افتراض: الأشهر المعروضة هي الأشهر اللي انتهت، الأحدث أولًا.
 */
class MonthlyStatusController extends Controller
{
    private const HQ_PIPELINE = ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval'];

    public function __invoke(Request $request): JsonResponse
    {
        $n = min(max((int) $request->query('months', 6), 1), 24);

        // آخر شهر انتهى، وقبله n-1 شهر
        $last = CarbonImmutable::now(MF::TZ)->startOfMonth()->subMonth();
        $months = collect(range(0, $n - 1))->map(function ($i) use ($last) {
            $ym = $last->subMonths($i)->format('Y-m');

            return ['month' => $ym, 'due' => MF::dueDate($ym)->toDateString(), 'late' => MF::isLate($ym)];
        });

        $sites = DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']);

        $reports = DB::table('monthly_reports')
            ->whereIn('month', $months->pluck('month'))
            ->where('is_archived', false)
            ->get(['id', 'site_code', 'month', 'stage', 'reference_no', 'return_reason'])
            ->keyBy(fn ($r) => $r->site_code.'|'.$r->month);

        $grid = $sites->map(fn ($s) => [
            'code'  => $s->code,
            'name'  => $s->name,
            'cells' => $months->map(function ($m) use ($s, $reports) {
                $r = $reports->get($s->code.'|'.$m['month']);

                return [
                    'month'    => $m['month'],
                    'id'       => $r && ! in_array($r->stage, ['Draft', 'SiteReview'], true) ? $r->id : null,
                    'ref'      => $r?->reference_no,
                    'stage'    => $r?->stage,
                    'status'   => match (true) {
                        $r && $r->stage === 'Closed'                          => 'approved',
                        $r && in_array($r->stage, self::HQ_PIPELINE, true)    => 'in_stage',
                        $r && $r->stage === 'SiteReview'                      => 'site',
                        $m['late']                                            => 'late',
                        default                                               => 'not_sent',
                    },
                    'returned' => $r && $r->stage === 'Draft' && trim((string) $r->return_reason) !== '',
                ];
            })->values(),
        ])->values();

        $pipeline = DB::table('monthly_reports as m')
            ->join('sites as s', 's.code', '=', 'm.site_code')
            ->whereIn('m.stage', self::HQ_PIPELINE)
            ->where('m.is_archived', false)
            ->orderBy('m.arrived_at_hq')
            ->orderBy('m.id')
            ->get(['m.id', 'm.reference_no', 'm.site_code', 's.name as site', 'm.month', 'm.stage', 'm.arrived_at_hq'])
            ->map(fn ($r) => [
                'id'           => $r->id,
                'reference_no' => $r->reference_no,
                'site_code'    => $r->site_code,
                'site'         => $r->site,
                'month'        => $r->month,
                'stage'        => $r->stage,
                'arrived_at'   => $r->arrived_at_hq,
            ]);

        return response()->json(['months' => $months->values(), 'grid' => $grid, 'pipeline' => $pipeline]);
    }
}