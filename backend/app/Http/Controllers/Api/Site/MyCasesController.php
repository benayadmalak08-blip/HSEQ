<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/// بلاغات المستخدم المرسلة، الأحدث أولًا، 20 في كل صفحة (FR-25)
class MyCasesController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $cases = DB::table('cases')
            ->where('created_by', $request->user()->id)
            ->orderByDesc('id')
            ->select('id', 'reference_no', 'client_id', 'case_type_code', 'title',
                     'stage', 'event_date', 'likelihood', 'severity', 'created_at')
            ->paginate(20);

        $cases->getCollection()->transform(function ($c) {
            $c->risk_score = RiskLevel::score($c->likelihood, $c->severity);
            $c->risk_level = RiskLevel::level($c->risk_score);

            return $c;
        });

        return response()->json($cases);
    }
}