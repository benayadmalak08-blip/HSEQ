<?php

namespace App\Support;

use App\Support\WeeklyFigures as WF;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * التقرير الأسبوعي المجمّع (MOG-HSEQ-Weekly) — الأقسام الآلية (FR-71):
 * تُبنى من تقارير الحقول الأسبوعية المعتمدة (Closed) للأسبوع ومن البلاغات ووحدة الجودة.
 * الحقل اللي ما اعتُمدش تقريره ما يدخلش (UC-38 3أ)، ويظهر في قائمة «الناقصة».
 *
 * ترتيب الأقسام حسب نموذج الشركة:
 *  1  HSE Statistics (السلامة، الصحة، البيئة، التمارين، ساعات التدريب)      آلي
 *  2  Audits and Assessments                                                آلي (الجودة) + ملاحظات يدوية
 *  3  Certification                                                         آلي
 *  4–9 أنشطة الحقول: MCX، SPF، Bouri، A100، Elfeel، Wafa                    آلي (قسم الأنشطة في تقرير الحقل)
 *  10 أنشطة طرابلس · 11 أنشطة بنغازي                                         يدوي
 *  12 QA–QC Activities: حالات عدم المطابقة المسجّلة في الأسبوع آليًا + أنشطة منسق الجودة
 *  13 Environment section                                                   يدوي
 *  14 Accident and incident (Near miss)                                     آلي (من البلاغات)
 */
class ConsolidatedWeeklyFigures
{
    /** ترتيب الحقول في الأقسام 4–9 كما في نموذج الشركة */
    public const SITE_ORDER = ['MCX' => 4, 'SPF' => 5, 'Bouri' => 6, 'A100' => 7, 'Elfeel' => 8, 'Wafa' => 9];

    /** الموعد: اليوم الثالث بعد نهاية الأسبوع (FR-131) */
    public static function dueDate(CarbonImmutable $from): CarbonImmutable
    {
        return $from->addDays(6)->addDays(3);
    }

    public static function isLate(CarbonImmutable $from): bool
    {
        return CarbonImmutable::now(WF::TZ)->greaterThan(self::dueDate($from)->endOfDay());
    }

    /** MOG-HSEQ-Weekly-35-2026 */
    public static function reference(CarbonImmutable $from): string
    {
        [$no, $year] = WF::weekNumber($from);

        return sprintf('MOG-HSEQ-Weekly-%02d-%d', $no, $year);
    }

    /** الحقول الداخلة (تقريرها معتمد) والناقصة */
    public static function coverage(string $from): array
    {
        $sites = DB::table('sites')->where('is_active', true)->get(['code', 'name']);
        $closed = DB::table('weekly_reports')->where('period_from', $from)->where('stage', 'Closed')
            ->pluck('stage', 'site_code');
        $stage = DB::table('weekly_reports')->where('period_from', $from)->pluck('stage', 'site_code');

        $in = $sites->filter(fn ($s) => isset($closed[$s->code]))->values();
        $missing = $sites->reject(fn ($s) => isset($closed[$s->code]))
            ->map(fn ($s) => ['code' => $s->code, 'name' => $s->name, 'stage' => $stage[$s->code] ?? null])->values();

        return ['included' => $in, 'missing' => $missing, 'total' => $sites->count()];
    }

    /** كل الأقسام الآلية */
    public static function build(CarbonImmutable $from): array
    {
        $to = $from->addDays(6);
        $cov = self::coverage($from->toDateString());
        $codes = $cov['included']->pluck('code')->all();
        $names = DB::table('sites')->pluck('name', 'code');

        $reports = DB::table('weekly_reports')->where('period_from', $from->toDateString())
            ->where('stage', 'Closed')->whereIn('site_code', $codes ?: ['-'])->get()->keyBy('site_code');

        // آلي كل حقل (من البلاغات): الإحصائيات والبيئة وملخص الحوادث
        $auto = [];
        foreach ($codes as $c) {
            $auto[$c] = WF::auto($c, $from, $to);
        }

        // ما فيش حقل داخل: نفس البنود بأصفار (باش الجداول تظهر كاملة)
        $base = $auto ?: ['-' => WF::auto('-', $from, $to)];

        return [
            'from'       => $from->toDateString(),
            'to'         => $to->toDateString(),
            'included'   => $cov['included'],
            'missing'    => $cov['missing'],
            'sites_total' => $cov['total'],
            'statistics' => self::statistics($base, $to),
            'health'     => self::sumTable('health', $reports),
            'environment' => self::environment($base),
            'drills'     => self::sumTable('drills', $reports),
            'training'   => self::training($reports, $names),
            'audits'     => QualityFigures::period($from->toDateString(), $to->toDateString()),
            'certificates' => self::sumTable('certificates', $reports),
            'sites'      => self::siteActivities($reports, $names),
            'nonconformities' => self::nonconformities($from, $to),
            'incidents'  => self::incidents($auto, $names),
        ];
    }

    // ---------------------------------------------------------------

    /** القسم 1.1: جمع جداول الإحصائيات لكل الحقول الداخلة + آخر LTI */
    private static function statistics(array $auto, CarbonImmutable $to): array
    {
        $sum = [];
        foreach (['incidents', 'accidents', 'observations'] as $g) {
            $rows = [];
            foreach ($auto as $a) {
                foreach ($a['statistics'][$g] as $r) {
                    $rows[$r['key']] ??= ['key' => $r['key'], 'label' => $r['label'], 'value' => 0];
                    $rows[$r['key']]['value'] += (int) $r['value'];
                }
            }
            $sum[$g] = array_values($rows);
        }

        // LTI: من كل البلاغات اللي وصلت الإدارة لين نهاية الأسبوع
        $lti = fn () => DB::table('cases as c')->join('incident_details as i', 'i.case_id', '=', 'c.id')
            ->whereIn('c.stage', WF::AT_HQ)->where('c.case_type_code', 'INC')
            ->where('i.harm_type', 'Injury')->where('i.grade_or_class', 'LTI')
            ->whereDate('c.event_date', '<=', $to->toDateString());
        $last = $lti()->max('c.event_date');
        $sum['last_lti'] = $last ? substr((string) $last, 0, 10) : null;
        $sum['days_since_lti'] = $last ? (int) CarbonImmutable::parse($last)->startOfDay()->diffInDays($to->startOfDay()) : null;
        $sum['lti_year'] = $lti()->whereYear('c.event_date', $to->year)->count();

        return $sum;
    }

    /** جمع جدول يدوي (الصحة / التمارين / الشهادات) من تقارير الحقول الداخلة */
    private static function sumTable(string $section, $reports): array
    {
        $schema = WF::schema()[$section];
        $out = [];
        foreach ($schema['tables'] as $t) {
            $rows = [];
            foreach ($t['rows'] as $rk => $rl) {
                $vals = [];
                foreach ($t['cols'] as $ck => $_) {
                    $vals[$ck] = 0;
                    foreach ($reports as $r) {
                        $vals[$ck] += WF::fill($section, $r->{$section})[$t['key']][$rk][$ck] ?? 0;
                    }
                }
                $rows[] = ['key' => $rk, 'label' => $rl, 'values' => $vals, 'total' => array_sum($vals)];
            }
            $out[] = ['key' => $t['key'], 'cols' => $t['cols'], 'rows' => $rows, 'row_total' => $t['row_total']];
        }

        return $out;
    }

    /** القسم 1.3: البيئة (عدد وكميات) */
    private static function environment(array $auto): array
    {
        $rows = [];
        foreach ($auto as $a) {
            foreach ($a['environment'] as $r) {
                $rows[$r['key']] ??= ['key' => $r['key'], 'label' => $r['label'], 'value' => $r['value'] === null ? null : 0];
                if ($r['value'] !== null) {
                    $rows[$r['key']]['value'] = round(($rows[$r['key']]['value'] ?? 0) + $r['value'], 3);
                }
            }
        }

        return array_values($rows);
    }

    /** القسم 1.5: ساعات التدريب لكل حقل: الحضور / الساعات لكل مجال */
    private static function training($reports, $names): array
    {
        $out = [];
        foreach (self::SITE_ORDER as $code => $_) {
            if (! isset($reports[$code])) {
                continue;
            }
            $t = WF::fill('training_hours', $reports[$code]->training_hours)['main'];
            $row = ['code' => $code, 'site' => $names[$code] ?? $code];
            foreach (['safety', 'environment', 'health'] as $d) {
                $row[$d] = ['attendees' => $t['attendees'][$d] ?? 0, 'hours' => $t['total_hours'][$d] ?? 0];
            }
            $out[] = $row;
        }

        return $out;
    }

    /** الأقسام 4–9: أنشطة كل حقل (من قسم الأنشطة في تقريره المعتمد) */
    private static function siteActivities($reports, $names): array
    {
        $out = [];
        foreach (self::SITE_ORDER as $code => $no) {
            $r = $reports[$code] ?? null;
            $parts = $r ? WF::fillActivities($r->activities) : null;
            $out[] = [
                'no'       => $no,
                'code'     => $code,
                'site'     => $names[$code] ?? $code,
                'included' => (bool) $r,
                'ref'      => $r->reference_no ?? null,
                'parts'    => $parts ? array_filter(array_map(fn ($k, $label) => ['label' => $label, 'text' => trim($parts[$k])],
                    array_keys(WF::ACTIVITY_PARTS), WF::ACTIVITY_PARTS), fn ($p) => $p['text'] !== '') : [],
            ];
        }
        foreach ($out as &$o) {
            $o['parts'] = array_values($o['parts']);
        }

        return $out;
    }

    /** القسم 12: حالات عدم المطابقة المسجّلة في الأسبوع (آلي) */
    private static function nonconformities(CarbonImmutable $from, CarbonImmutable $to): array
    {
        return DB::table('nonconformities as n')->join('audits as a', 'a.id', '=', 'n.audit_id')
            ->leftJoin('sites as s', 's.code', '=', 'a.site_code')
            ->whereBetween('n.nc_date', [$from->toDateString(), $to->toDateString()])
            ->orderBy('n.nc_date')
            ->get(['n.reference_no', 'n.title', 'n.nc_date', 'n.stage', 's.name as site'])
            ->map(fn ($n) => (array) $n + ['date' => substr((string) $n->nc_date, 0, 10)])
            ->all();
    }

    /** القسم 14: الحوادث وشبه الحوادث، مجمّعة حسب الحقل */
    private static function incidents(array $auto, $names): array
    {
        $out = [];
        foreach (self::SITE_ORDER as $code => $_) {
            $list = $auto[$code]['incidents_brief'] ?? [];
            if ($list) {
                $out[] = ['code' => $code, 'site' => $names[$code] ?? $code, 'items' => $list];
            }
        }

        return $out;
    }
}