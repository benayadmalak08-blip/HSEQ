<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use App\Support\WeeklyFigures as WF;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * FR-91: خريطة البلاغات لأدوار الإدارة — مواقع البلاغات ملوّنة حسب مستوى الخطورة.
 * GET /hq/map?site=&type=&risk=Low|Medium|High&status=open|closed&from=&to=
 *
 * - البلاغات اللي وصلت الإدارة وعندها إحداثيات، وغير مؤرشفة.
 * - الضغط على نقطة يقرّب لموقعها ويفتح صفحة البلاغ، وصفحة البلاغ تفتح الخريطة على موقعه.
 * - للقراءة فقط.
 */
class MapController extends Controller
{
    private const TYPES = ['UA', 'UC', 'NM', 'INC'];
    private const RISKS = ['Low', 'Medium', 'High'];

    public function __invoke(Request $request): JsonResponse
    {
        $site = $request->query('site');
        $type = in_array($request->query('type'), self::TYPES, true) ? $request->query('type') : null;
        $risk = in_array($request->query('risk'), self::RISKS, true) ? $request->query('risk') : null;
        $status = $request->query('status');
        $date = fn (string $k) => preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) $request->query($k)) ? $request->query($k) : null;
        $from = $date('from');
        $to = $date('to');

        $points = DB::table('cases as c')
            ->join('sites as s', 's.code', '=', 'c.site_code')
            ->whereIn('c.stage', WF::AT_HQ)
            ->where('c.is_archived', false)
            ->whereNotNull('c.latitude')
            ->whereNotNull('c.longitude')
            ->when($site, fn ($w) => $w->where('c.site_code', $site))
            ->when($type, fn ($w) => $w->where('c.case_type_code', $type))
            ->when($status === 'closed', fn ($w) => $w->where('c.stage', 'Closed'))
            ->when($status === 'open', fn ($w) => $w->where('c.stage', '!=', 'Closed'))
            ->when($from, fn ($w) => $w->whereDate('c.event_date', '>=', $from))
            ->when($to, fn ($w) => $w->whereDate('c.event_date', '<=', $to))
            ->orderByDesc('c.event_date')
            ->get(['c.id', 'c.reference_no', 'c.case_type_code as type', 'c.title', 'c.event_date', 'c.stage',
                'c.likelihood', 'c.severity', 'c.latitude', 'c.longitude', 'c.site_code', 's.name as site'])
            ->map(function ($c) {
                $score = $c->likelihood && $c->severity ? RiskLevel::score((int) $c->likelihood, (int) $c->severity) : null;

                return [
                    'id'           => $c->id,
                    'reference_no' => $c->reference_no,
                    'type'         => $c->type,
                    'title'        => $c->title,
                    'event_date'   => substr((string) $c->event_date, 0, 10),
                    'stage'        => $c->stage,
                    'site_code'    => $c->site_code,
                    'site'         => $c->site,
                    'lat'          => (float) $c->latitude,
                    'lng'          => (float) $c->longitude,
                    'risk_score'   => $score,
                    'risk_level'   => $score ? RiskLevel::level($score) : null,
                ];
            })
            ->when($risk, fn ($list) => $list->where('risk_level', $risk))
            ->values();

        return response()->json([
            'points' => $points,
            'sites'  => DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']),
            'counts' => [
                'High'   => $points->where('risk_level', 'High')->count(),
                'Medium' => $points->where('risk_level', 'Medium')->count(),
                'Low'    => $points->where('risk_level', 'Low')->count(),
            ],
        ]);
    }
}