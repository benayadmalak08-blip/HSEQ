<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/// بلاغات المستخدم المرسلة، الأحدث أولًا، 20 في كل صفحة (FR-25)
/// فلاتر اختيارية: status=review|exec|closed ، type=UA|UC|NM|INC
class MyCasesController extends Controller
{
    private const STATUS = [
        'review' => ['SiteReview', 'HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval'],
        'exec' => ['InExecution'],
        'closed' => ['Closed'],
    ];

    private const TYPES = ['UA', 'UC', 'NM', 'INC'];

    public function __invoke(Request $request): JsonResponse
    {
        $status = $request->query('status');
        $type = $request->query('type');

        $cases = DB::table('cases')
            ->where('created_by', $request->user()->id)
            ->when(isset(self::STATUS[$status]), fn ($q) => $q->whereIn('stage', self::STATUS[$status]))
                        // المُرجَع إلى الأخصائي: مسودة ومعها سبب الإرجاع
            ->when($status === 'returned', fn ($q) => $q->where('stage', 'Draft')->whereNotNull('return_reason'))
            ->when(in_array($type, self::TYPES, true), fn ($q) => $q->where('case_type_code', $type))
            ->orderByDesc('id')
            ->select('id', 'reference_no', 'client_id', 'case_type_code', 'title',
                     'stage', 'return_reason', 'event_date','likelihood', 'severity', 'created_at')
            // أول صورة للبلاغ (للعرض في الرئيسية)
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

        return response()->json($cases);
    }
}