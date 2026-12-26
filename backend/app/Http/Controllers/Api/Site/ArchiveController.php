<?php

namespace App\Http\Controllers\Api\Site;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/**
 * الأرشيف للقراءة فقط (UC-25، FR-100، FR-101): قسم البلاغات وقسم التقارير.
 * مستخدم الحقل يرى أرشيف حقله فقط.
 * البحث: q = الرقم أو العنوان أو المكان، year = السنة.
 */
class ArchiveController extends Controller
{
    // GET /archive/cases: البلاغات المؤرشفة لحقل المستخدم، 20 في كل صفحة
    public function cases(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;
        $q = trim((string) $request->query('q', ''));
        $year = (string) $request->query('year', '');

        $base = DB::table('cases')
            ->where('is_archived', true)
            ->where('site_code', $site);

        // السنوات الموجودة (لقائمة الفلتر)
        $years = (clone $base)
            ->whereNotNull('event_date')
            ->selectRaw('DISTINCT YEAR(event_date) as y')
            ->orderByDesc('y')
            ->pluck('y');

        $page = $base
            ->when($q !== '', fn ($w) => $w->where(fn ($x) => $x
                ->where('reference_no', 'like', "%{$q}%")
                ->orWhere('title', 'like', "%{$q}%")
                ->orWhere('location', 'like', "%{$q}%")
                ->orWhere('event_site', 'like', "%{$q}%")))
            ->when(ctype_digit($year), fn ($w) => $w->whereYear('event_date', (int) $year))
            ->orderByDesc('event_date')
            ->orderByDesc('id')
            ->select('id', 'reference_no', 'case_type_code', 'title', 'location',
                     'event_date', 'stage', 'likelihood', 'severity')
            ->paginate(20)
            ->withQueryString();

        $page->getCollection()->transform(function ($c) {
            $score = $c->likelihood && $c->severity
                ? RiskLevel::score((int) $c->likelihood, (int) $c->severity) : null;
            $c->risk_score = $score;
            $c->risk_level = $score ? RiskLevel::level($score) : null;

            return $c;
        });

        return response()->json(['years' => $years] + $page->toArray());
    }

    // GET /archive/reports: الأسبوعية والشهرية المؤرشفة + التقارير السابقة PDF
    public function reports(Request $request): JsonResponse
    {
        $site = $request->user()->site_code;
        $q = trim((string) $request->query('q', ''));
        $year = (string) $request->query('year', '');

        $weekly = DB::table('weekly_reports')
            ->where('site_code', $site)->where('is_archived', true)
            ->get(['id', 'reference_no', 'period_from', 'period_to'])
            ->map(fn ($r) => [
                'kind'   => 'weekly',
                'id'     => $r->id,
                'title'  => $r->reference_no,
                'period' => substr((string) $r->period_from, 0, 10).' → '.substr((string) $r->period_to, 0, 10),
                'year'   => (int) substr((string) $r->period_to, 0, 4),
                'sort'   => (string) $r->period_from,
                'url'    => null,
            ]);

        $monthly = DB::table('monthly_reports')
            ->where('site_code', $site)->where('is_archived', true)
            ->get(['id', 'reference_no', 'month'])
            ->map(fn ($r) => [
                'kind'   => 'monthly',
                'id'     => $r->id,
                'title'  => $r->reference_no,
                'period' => $r->month,
                'year'   => (int) substr($r->month, 0, 4),
                'sort'   => $r->month.'-01',
                'url'    => null,
            ]);

        // التقارير السابقة: ملفات PDF كما هي (FR-99)
        $legacy = DB::table('legacy_reports')
            ->where('site_code', $site)
            ->get(['id', 'type', 'period_text', 'pdf_path'])
            ->map(fn ($r) => [
                'kind'   => 'legacy',
                'id'     => $r->id,
                'title'  => $r->period_text,
                'period' => $r->type, // Weekly أو Monthly
                'year'   => preg_match('/(19|20)\d{2}/', $r->period_text, $m) ? (int) $m[0] : null,
                'sort'   => '0000',
                'url'    => Storage::url($r->pdf_path),
            ]);

        $items = $weekly->concat($monthly)->concat($legacy)
            ->filter(fn ($r) => $q === ''
                || str_contains(mb_strtolower((string) $r['title']), mb_strtolower($q))
                || str_contains((string) $r['period'], $q))
            ->filter(fn ($r) => ! ctype_digit($year) || $r['year'] === (int) $year)
            ->sortByDesc('sort')
            ->values();

        $years = $weekly->concat($monthly)->concat($legacy)
            ->pluck('year')->filter()->unique()->sortDesc()->values();

        return response()->json(['years' => $years, 'items' => $items]);
    }
}