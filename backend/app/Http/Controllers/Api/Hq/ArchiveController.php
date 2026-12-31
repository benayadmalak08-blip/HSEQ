<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\RiskLevel;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/**
 * أرشيف الإدارة للقراءة فقط (UC-25، FR-100، FR-101): كل الحقول، مع تصفية الحقل.
 * قسمين: البلاغات والتقارير. البحث: q = الرقم أو العنوان أو المكان، year = السنة، site = الحقل.
 * فتح العنصر يكون بصفحته العادية في الإدارة (صفحة البلاغ / التقرير)، وهي للقراءة فقط لأنه مغلق.
 */
class ArchiveController extends Controller
{
    // GET /hq/archive/cases — 20 في كل صفحة
    public function cases(Request $request): JsonResponse
    {
        $q = trim((string) $request->query('q', ''));
        $year = (string) $request->query('year', '');
        $site = $request->query('site') ?: null;

        $base = DB::table('cases as c')
            ->where('c.is_archived', true)
            ->when($site, fn ($w) => $w->where('c.site_code', $site));

        // السنوات الموجودة (لقائمة الفلتر) — substr يخدم على MySQL وSQLite
        $years = (clone $base)->whereNotNull('c.event_date')
            ->selectRaw('DISTINCT substr(c.event_date, 1, 4) as y')
            ->pluck('y')->map(fn ($y) => (int) $y)->sortDesc()->values();

        $page = $base
            ->leftJoin('sites as s', 's.code', '=', 'c.site_code')
            ->when($q !== '', fn ($w) => $w->where(fn ($x) => $x
                ->where('c.reference_no', 'like', "%{$q}%")
                ->orWhere('c.title', 'like', "%{$q}%")
                ->orWhere('c.location', 'like', "%{$q}%")
                ->orWhere('c.event_site', 'like', "%{$q}%")))
            ->when(ctype_digit($year), fn ($w) => $w->whereYear('c.event_date', (int) $year))
            ->orderByDesc('c.event_date')
            ->orderByDesc('c.id')
            ->select('c.id', 'c.reference_no', 'c.case_type_code', 'c.title', 'c.location', 'c.site_code',
                's.name as site', 'c.event_date', 'c.likelihood', 'c.severity', 'c.is_imported')
            ->paginate(20)
            ->withQueryString();

        $page->getCollection()->transform(function ($c) {
            $score = $c->likelihood && $c->severity
                ? RiskLevel::score((int) $c->likelihood, (int) $c->severity) : null;
            $c->risk_score = $score;
            $c->risk_level = $score ? RiskLevel::level($score) : null;
            $c->event_date = $c->event_date ? substr((string) $c->event_date, 0, 10) : null;
            $c->is_imported = (bool) $c->is_imported;

            return $c;
        });

        return response()->json(['years' => $years, 'sites' => $this->sites()] + $page->toArray());
    }

    // GET /hq/archive/reports — الأسبوعية والشهرية المؤرشفة + التقارير السابقة PDF (FR-99)
    public function reports(Request $request): JsonResponse
    {
        $q = trim((string) $request->query('q', ''));
        $year = (string) $request->query('year', '');
        $site = $request->query('site') ?: null;
        $names = DB::table('sites')->pluck('name', 'code');

        $weekly = DB::table('weekly_reports')->where('is_archived', true)
            ->when($site, fn ($w) => $w->where('site_code', $site))
            ->get(['id', 'reference_no', 'site_code', 'period_from', 'period_to'])
            ->map(fn ($r) => [
                'kind'   => 'weekly',
                'id'     => $r->id,
                'title'  => $r->reference_no,
                'site'   => $names[$r->site_code] ?? $r->site_code,
                'period' => substr((string) $r->period_from, 0, 10).' → '.substr((string) $r->period_to, 0, 10),
                'year'   => (int) substr((string) $r->period_to, 0, 4),
                'sort'   => (string) $r->period_from,
                'url'    => null,
            ]);

        $monthly = DB::table('monthly_reports')->where('is_archived', true)
            ->when($site, fn ($w) => $w->where('site_code', $site))
            ->get(['id', 'reference_no', 'site_code', 'month'])
            ->map(fn ($r) => [
                'kind'   => 'monthly',
                'id'     => $r->id,
                'title'  => $r->reference_no,
                'site'   => $names[$r->site_code] ?? $r->site_code,
                'period' => $r->month,
                'year'   => (int) substr($r->month, 0, 4),
                'sort'   => $r->month.'-01',
                'url'    => null,
            ]);

        $legacy = DB::table('legacy_reports')
            ->when($site, fn ($w) => $w->where('site_code', $site))
            ->get(['id', 'type', 'site_code', 'period_text', 'pdf_path'])
            ->map(fn ($r) => [
                'kind'   => 'legacy',
                'id'     => $r->id,
                'title'  => $r->period_text,
                'site'   => $names[$r->site_code] ?? $r->site_code,
                'period' => $r->type, // Weekly أو Monthly
                'year'   => preg_match('/(19|20)\d{2}/', $r->period_text, $m) ? (int) $m[0] : null,
                'sort'   => '0000',
                'url'    => Storage::url($r->pdf_path),
            ]);

        $all = $weekly->concat($monthly)->concat($legacy);
        $items = $all
            ->filter(fn ($r) => $q === ''
                || str_contains(mb_strtolower((string) $r['title']), mb_strtolower($q))
                || str_contains((string) $r['period'], $q))
            ->filter(fn ($r) => ! ctype_digit($year) || $r['year'] === (int) $year)
            ->sortByDesc('sort')
            ->values();

        return response()->json([
            'years' => $all->pluck('year')->filter()->unique()->sortDesc()->values(),
            'sites' => $this->sites(),
            'items' => $items,
        ]);
    }

    private function sites()
    {
        return DB::table('sites')->orderBy('name')->get(['code', 'name']);
    }
}