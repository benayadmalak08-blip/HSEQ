<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Api\Site\WeeklyReportController;
use App\Support\WeeklyFigures as WF;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * GET /hq/weekly-reports/{id}: صفحة التقرير الأسبوعي لأدوار الإدارة — للقراءة فقط.
 * نفس محتوى التقرير في التطبيق (الأقسام الآلية واليدوية والأنشطة والمعدات)،
 * لأي حقل، بعد وصوله إلى الإدارة.
 */
class ShowWeeklyReportController extends WeeklyReportController
{
    public function __invoke(Request $request, int $id): JsonResponse
    {
        $row = $this->mine($request, $id);
        $data = $this->payload($row);

        $extra = DB::table('weekly_reports as w')
            ->join('sites as s', 's.code', '=', 'w.site_code')
            ->leftJoin('users as u', 'u.id', '=', 'w.created_by')
            ->where('w.id', $id)
            ->first(['s.name as site', 'u.name as created_by', 'w.arrived_at_hq']);

        return response()->json($data + [
            'site'        => $extra->site,
            'created_by'  => $extra->created_by,
            'arrived_at'  => $extra->arrived_at_hq,
        ]);
    }

    /** أي حقل، بعد وصوله إلى الإدارة فقط */
    protected function mine(Request $request, int $id): object
    {
        $row = DB::table('weekly_reports')->where('id', $id)->whereIn('stage', WF::AT_HQ)->first();
        abort_if(! $row, 404);

        return $row;
    }
}