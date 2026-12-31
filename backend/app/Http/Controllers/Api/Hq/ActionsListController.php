<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use Carbon\Carbon;
use Illuminate\Database\Query\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * UC-16 / FR-46: متابعة إجراءات الحقول — للقراءة فقط.
 * GET /hq/actions?site=&status=open|late|closed&q=&page=
 *
 * - الإجراءات المعتمدة فقط: بلاغها «معتمد – قيد التنفيذ» أو «مغلق»، وغير مؤرشف.
 *   (قبل الاعتماد تكون الإجراءات مقترحة في البلاغ ولم تُعتمد بعد.)
 * - مفتوح = لم يُغلق، ومتأخر = مفتوح لم يُنفَّذ أو أُرجع وفات موعده، ومغلق = أغلقه المدير.
 * - الأرقام الثلاثة تتبع الحقل والبحث، لا الحالة، فتبقى ظاهرة كلها.
 */
class ActionsListController extends Controller
{
    private const PER_PAGE = 25;
    private const NOT_DONE = ['NotSubmitted', 'ReturnedToSpecialist'];

    public function __invoke(Request $request): JsonResponse
    {
        $today = now('Africa/Tripoli')->toDateString();
        $status = $request->query('status');
        $page = max(1, (int) $request->query('page', 1));

        // الأرقام: نفس الحقل والبحث، كل الحالات
        $base = $this->base($request);
        $totals = [
            'open'   => (clone $base)->where('a.closure_stage', '!=', 'Closed')->count(),
            'late'   => (clone $base)->whereIn('a.closure_stage', self::NOT_DONE)->where('a.due_date', '<', $today)->count(),
            'closed' => (clone $base)->where('a.closure_stage', 'Closed')->count(),
        ];

        $query = $this->base($request);
        match ($status) {
            'open'   => $query->where('a.closure_stage', '!=', 'Closed'),
            'late'   => $query->whereIn('a.closure_stage', self::NOT_DONE)->where('a.due_date', '<', $today),
            'closed' => $query->where('a.closure_stage', 'Closed'),
            default  => null,
        };
        $total = (clone $query)->count();

        $items = $query
            // المتأخر فوق، بعده الأقرب موعدًا، والمغلق في الآخر
            ->orderByRaw("CASE WHEN a.closure_stage = 'Closed' THEN 1 ELSE 0 END")
            ->orderBy('a.due_date')
            ->orderBy('a.id')
            ->forPage($page, self::PER_PAGE)
            ->get([
                'a.id', 'a.description', 'a.type', 'a.due_date', 'a.closure_stage', 'a.closed_at',
                'd.name as department', 'c.id as case_id', 'c.reference_no', 'c.site_code', 's.name as site',
            ])
            ->map(function ($a) use ($today) {
                $due = substr((string) $a->due_date, 0, 10);
                $late = in_array($a->closure_stage, self::NOT_DONE, true) && $due < $today;

                return [
                    'id'            => $a->id,
                    'case_id'       => $a->case_id,
                    'reference_no'  => $a->reference_no,
                    'site_code'     => $a->site_code,
                    'site'          => $a->site,
                    'description'   => $a->description,
                    'type'          => $a->type,
                    'department'    => $a->department,
                    'due_date'      => $due,
                    'closure_stage' => $a->closure_stage,
                    'closed_at'     => $a->closed_at ? substr((string) $a->closed_at, 0, 10) : null,
                    'late'          => $late,
                    'days_late'     => $late ? (int) abs(Carbon::parse($due)->diffInDays(Carbon::parse($today))) : 0,
                ];
            });

        return response()->json([
            'totals'   => $totals,
            'total'    => $total,
            'page'     => $page,
            'per_page' => self::PER_PAGE,
            'sites'    => DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']),
            'items'    => $items,
        ]);
    }

    /** الإجراءات المعتمدة بعد تصفية الحقل والبحث */
    private function base(Request $request): Builder
    {
        $site = $request->query('site');
        $q = trim((string) $request->query('q', ''));

        return DB::table('case_actions as a')
            ->join('cases as c', 'c.id', '=', 'a.case_id')
            ->join('sites as s', 's.code', '=', 'c.site_code')
            ->join('departments as d', 'd.id', '=', 'a.department_id')
            ->whereIn('c.stage', ['InExecution', 'Closed'])
            ->where('c.is_archived', false)
            ->when($site, fn ($w) => $w->where('c.site_code', $site))
            ->when($q !== '', fn ($w) => $w->where(fn ($x) => $x
                ->where('c.reference_no', 'like', "%{$q}%")
                ->orWhere('a.description', 'like', "%{$q}%")));
    }
}