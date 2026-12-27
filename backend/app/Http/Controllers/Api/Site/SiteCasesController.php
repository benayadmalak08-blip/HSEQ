<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * GET /review/cases?status=&type=&page=: كل بلاغات حقل منسق HSEQ – الحقل (FR-26، UC-47)
 * نفس شكل GET /cases/mine، والشرط: الحقل بدل «من سجّله»، دون المؤرشف.
 * status: pending (بانتظار مراجعتي) | returned (مُرجَع) | review (في الإدارة) | exec | closed
 */
class SiteCasesController extends Controller
{
    private const STATUS = [
        'pending' => ['SiteReview'],
        'review'  => ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval'],
        'exec'    => ['InExecution'],
        'closed'  => ['Closed'],
    ];

    private const TYPES = ['UA', 'UC', 'NM', 'INC'];

    public function __invoke(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;
        $status = (string) $request->query('status', '');
        $type = (string) $request->query('type', '');

        $base = fn () => DB::table('cases')
            ->where('site_code', $site)
            ->where('is_archived', false);

        $cases = $base()
            ->when(isset(self::STATUS[$status]), fn ($q) => $q->whereIn('stage', self::STATUS[$status]))
            // المُرجَع إلى الأخصائي: مسودة ومعها سبب الإرجاع
            ->when($status === 'returned', fn ($q) => $q->where('stage', 'Draft')->whereNotNull('return_reason'))
            ->when(in_array($type, self::TYPES, true), fn ($q) => $q->where('case_type_code', $type))
            ->orderByDesc('id')
            ->select('id', 'reference_no', 'client_id', 'case_type_code', 'title',
                     'stage', 'return_reason', 'event_date', 'likelihood', 'severity', 'created_at')
            ->addSelect(['first_photo' => DB::table('case_photos')
                ->select('path')
                ->whereColumn('case_photos.case_id', 'cases.id')
                ->orderBy('id')
                ->limit(1)])
            ->paginate(20)
            ->withQueryString();

        $cases->getCollection()->transform(function ($c) {
            $c->risk_score = RiskLevel::score($c->likelihood, $c->severity);
            $c->risk_level = RiskLevel::level($c->risk_score);

            return $c;
        });

        // عدد كل حالة (لأرقام الفلاتر)
        $byStage = $base()->selectRaw('stage, COUNT(*) as n')->groupBy('stage')->pluck('n', 'stage');
        $counts = ['all' => (int) $byStage->sum()];
        foreach (self::STATUS as $key => $stages) {
            $counts[$key] = (int) collect($stages)->sum(fn ($s) => $byStage[$s] ?? 0);
        }
        $counts['returned'] = $base()->where('stage', 'Draft')->whereNotNull('return_reason')->count();

        return response()->json($cases->toArray() + ['counts' => $counts]);
    }
}