<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Api\Site\MonthlyReportController;
use App\Support\MonthlyFigures as MF;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * GET /hq/monthly-reports/{id}: صفحة التقرير الشهري لأدوار الإدارة — للقراءة فقط.
 * نفس محتوى التقرير في التطبيق (البنود بمصادرها، والأنشطة، والمشاكل المعلقة، وحوادث الشهر)،
 * لأي حقل، بعد وصوله إلى الإدارة.
 */
class ShowMonthlyReportController extends MonthlyReportController
{
    public function __invoke(Request $request, int $id): JsonResponse
    {
        $data = $this->payload($this->mine($request, $id));

        $extra = DB::table('monthly_reports as m')
            ->join('sites as s', 's.code', '=', 'm.site_code')
            ->leftJoin('users as u', 'u.id', '=', 'm.created_by')
            ->where('m.id', $id)
            ->first(['s.name as site', 'u.name as created_by', 'm.arrived_at_hq']);

        return response()->json($data + [
            'site'       => $extra->site,
            'created_by' => $extra->created_by,
            'arrived_at' => $extra->arrived_at_hq,
        ]);
    }

    /** أي حقل، بعد وصوله إلى الإدارة فقط */
    protected function mine(Request $request, int $id): object
    {
        $row = DB::table('monthly_reports')->where('id', $id)->whereIn('stage', MF::AT_HQ)->first();
        abort_if(! $row, 404);

        return $row;
    }
}