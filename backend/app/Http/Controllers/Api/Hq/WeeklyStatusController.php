<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\WeeklyFigures as WF;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * UC-29 / FR-54: جدول حالة التقارير الأسبوعية — الحقول × الأسابيع — للقراءة فقط.
 * FR-69: وتحته قائمة التقارير الأسبوعية اللي في مسار الإدارة الآن.
 * GET /hq/weekly?weeks=8
 *
 * حالة كل خانة (حقل × أسبوع):
 * - approved   معتمد: اعتمده مدير الإدارة («مغلق»)
 * - in_stage   في مرحلة من مسار الإدارة (المرحلة في stage)
 * - site       عند منسق HSEQ – الحقل
 * - late       لم يُرسَل وفات موعده (الأحد التالي لنهاية الأسبوع، FR-131)
 * - not_sent   لم يُرسَل وموعده لسا ما فاتش
 * returned = true لو رجع للحقل وما زال عنده.
 *
 * ⚠️ افتراض: الأسابيع المعروضة هي الأسابيع اللي انتهت (من الأحد للسبت)، الأحدث أولًا،
 * لأن التقرير يُعدّ بعد نهاية أسبوعه.
 */
class WeeklyStatusController extends Controller
{
    private const HQ_PIPELINE = ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval'];

    public function __invoke(Request $request): JsonResponse
    {
        $n = min(max((int) $request->query('weeks', 8), 1), 26);

        // آخر أسبوع انتهى، وقبله n-1 أسبوع
        $last = WF::weekStart(CarbonImmutable::now(WF::TZ))->subDays(7);
        $weeks = collect(range(0, $n - 1))->map(function ($i) use ($last) {
            $from = $last->subDays(7 * $i);
            [$no, $year] = WF::weekNumber($from);

            return [
                'from' => $from->toDateString(),
                'to'   => $from->addDays(6)->toDateString(),
                'no'   => $no,
                'year' => $year,
                'due'  => WF::dueDate($from)->toDateString(),
                'late' => WF::isLate($from),
            ];
        });

        $sites = DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']);

        $reports = DB::table('weekly_reports')
            ->whereIn('period_from', $weeks->pluck('from'))
            ->where('is_archived', false)
            ->get(['id', 'site_code', 'period_from', 'stage', 'reference_no', 'return_reason'])
            ->keyBy(fn ($r) => $r->site_code.'|'.substr((string) $r->period_from, 0, 10));

        $grid = $sites->map(fn ($s) => [
            'code'  => $s->code,
            'name'  => $s->name,
            'cells' => $weeks->map(function ($w) use ($s, $reports) {
                $r = $reports->get($s->code.'|'.$w['from']);

                return [
                    'from'     => $w['from'],
                    'id'       => $r && $r->stage !== 'Draft' && $r->stage !== 'SiteReview' ? $r->id : null,   // يفتح صفحته في الإدارة
                    'ref'      => $r?->reference_no,
                    'stage'    => $r?->stage,
                    'status'   => $this->status($r, $w['late']),
                    'returned' => $r && $r->stage === 'Draft' && trim((string) $r->return_reason) !== '',
                ];
            })->values(),
        ])->values();

        // FR-69: التقارير اللي في مسار الإدارة الآن، الأقدم وصولًا أولًا
        $pipeline = DB::table('weekly_reports as w')
            ->join('sites as s', 's.code', '=', 'w.site_code')
            ->whereIn('w.stage', self::HQ_PIPELINE)
            ->where('w.is_archived', false)
            ->orderBy('w.arrived_at_hq')
            ->orderBy('w.id')
            ->get(['w.id', 'w.reference_no', 'w.site_code', 's.name as site', 'w.period_from', 'w.period_to', 'w.stage', 'w.arrived_at_hq'])
            ->map(fn ($r) => [
                'id'           => $r->id,
                'reference_no' => $r->reference_no,
                'site_code'    => $r->site_code,
                'site'         => $r->site,
                'from'         => substr((string) $r->period_from, 0, 10),
                'to'           => substr((string) $r->period_to, 0, 10),
                'stage'        => $r->stage,
                'arrived_at'   => $r->arrived_at_hq,
            ]);

        return response()->json([
            'weeks'    => $weeks->values(),
            'grid'     => $grid,
            'pipeline' => $pipeline,
        ]);
    }

    private function status(?object $r, bool $late): string
    {
        return match (true) {
            $r && $r->stage === 'Closed'                     => 'approved',
            $r && in_array($r->stage, self::HQ_PIPELINE, true) => 'in_stage',
            $r && $r->stage === 'SiteReview'                 => 'site',
            $late                                            => 'late',
            default                                          => 'not_sent',
        };
    }
}