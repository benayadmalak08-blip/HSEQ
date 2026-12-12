<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * GET /api/lookups
 * القوائم التي يحتاجها نموذج البلاغ في التطبيق (الميزة 2، FR-12، FR-13، FR-17).
 */
class LookupsController extends Controller
{
    public function __invoke(Request $request)
    {
        $siteCode = $request->user()->site_code;

        return response()->json([
            // القوائم الثابتة: العناصر النشطة فقط
            'case_types' => DB::table('case_types')
                ->where('is_active', true)
                ->orderBy('code')
                ->get(['code', 'name']),

            'golden_rules' => DB::table('golden_rules')
                ->where('is_active', true)
                ->orderBy('name')
                ->get(['id', 'name']),

            'departments' => DB::table('departments')
                ->where('is_active', true)
                ->orderBy('name')
                ->get(['id', 'name']),

            // اقتراحات موقع الحدث: المكتوبة في بلاغات الحقل السابقة، الأكثر استخدامًا أولًا (FR-13)
            'event_sites' => DB::table('cases')
                ->where('site_code', $siteCode)
                ->whereNotNull('event_site')
                ->where('event_site', '!=', '')
                ->groupBy('event_site')
                ->orderByRaw('COUNT(*) DESC')
                ->limit(50)
                ->pluck('event_site'),

            // قوائم الحادث من config/hseq_lists.php
            'incident' => [
                'incident_types'     => config('hseq_lists.incident_types'),
                'spilled_materials'  => config('hseq_lists.spilled_materials'),
                'injured_categories' => config('hseq_lists.injured_categories'),
                'injury_grades'      => config('hseq_lists.injury_grades'),
                'illness_classes'    => config('hseq_lists.illness_classes'),
                'injury_kinds'       => config('hseq_lists.injury_kinds'),
                'illness_kinds'      => config('hseq_lists.illness_kinds'),
                'functions'          => config('hseq_lists.functions'),
                'immediate_causes'   => config('hseq_lists.immediate_causes'),
            ],
        ]);
    }
}