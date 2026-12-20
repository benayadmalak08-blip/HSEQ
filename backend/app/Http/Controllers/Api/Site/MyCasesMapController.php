<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/// بلاغات الأخصائي على الخريطة: الإحداثيات ومستوى الخطورة لكل بلاغ
class MyCasesMapController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $rows = DB::table('cases')
            ->where('created_by', $request->user()->id)
            ->whereNotNull('latitude')
            ->whereNotNull('longitude')
            ->orderByDesc('id')
            ->limit(500)
            ->get(['id', 'reference_no', 'case_type_code', 'title', 'stage',
                   'event_date', 'latitude', 'longitude', 'likelihood', 'severity']);

        $data = $rows->map(function ($c) {
            $score = RiskLevel::score($c->likelihood, $c->severity);

            return [
                'id'           => $c->id,
                'reference_no' => $c->reference_no,
                'type'         => $c->case_type_code,
                'title'        => $c->title,
                'stage'        => $c->stage,
                'event_date'   => $c->event_date,
                'lat'          => (float) $c->latitude,
                'lng'          => (float) $c->longitude,
                'risk_score'   => $score,
                'risk_level'   => RiskLevel::level($score),
            ];
        })->values();

        return response()->json(['data' => $data]);
    }
}