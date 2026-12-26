<?php

namespace App\Support;

use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * التقرير الشهري للحقل (UC-36، FR-55 إلى FR-64، FR-131):
 * بنود ملف الشركة «Site HSE Monthly Figures» بترتيبه، ولكل بند مصدره:
 *   M = يدوي يُدخله الأخصائي
 *   W = مجموع التقارير الأسبوعية المعتمدة التي ينتهي أسبوعها في الشهر (FR-58)
 *   R = من بلاغات الشهر التي وصلت الإدارة (FR-57)
 *   C = محسوب: المجاميع وLTIFR ومؤشر الشدة (FR-61)
 */
class MonthlyFigures
{
    public const TZ = 'Africa/Tripoli';

    // البلاغ «وصل إلى الإدارة» إذا تجاوز مراجعة منسق HSEQ – الحقل
    public const AT_HQ = ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'InExecution', 'Closed'];

    // التقرير الأسبوعي «معتمد» = اكتمل مساره
    public const WEEKLY_APPROVED = ['Closed'];

    // ---------------------------------------------------------------
    // الشهر والموعد: يوم 5 من الشهر التالي (FR-131)
    // ---------------------------------------------------------------

    public static function monthStart(string $ym): CarbonImmutable
    {
        return CarbonImmutable::createFromFormat('Y-m-d H:i:s', "{$ym}-01 00:00:00", self::TZ);
    }

    public static function dueDate(string $ym): CarbonImmutable
    {
        return self::monthStart($ym)->addMonth()->setDay(5);
    }

    public static function isLate(string $ym): bool
    {
        return CarbonImmutable::now(self::TZ)->greaterThan(self::dueDate($ym)->endOfDay());
    }

    /** انتهى الشهر؟ (شرط مسبق في UC-36) */
    public static function ended(string $ym): bool
    {
        return CarbonImmutable::now(self::TZ)->greaterThan(self::monthStart($ym)->endOfMonth());
    }

    /** ⚠️ افتراض: صيغة الرقم «الحقل-M الشهر-السنة» مثل A100-M12-2026 (الـ SRS لا يحدد صيغة) */
    public static function reference(string $site, string $ym): string
    {
        [$y, $m] = explode('-', $ym);

        return "{$site}-M{$m}-{$y}";
    }

    // ---------------------------------------------------------------
    // البنود بترتيب ملف الشركة. لكل سطر: المفتاح، الاسم، المصدر، وهل هو عدد صحيح
    // ---------------------------------------------------------------

    public static function schema(): array
    {
        $r = fn (string $k, string $label, string $src, bool $int = true) =>
            ['key' => $k, 'label' => $label, 'source' => $src, 'integer' => $int];

        return [
            ['key' => 'ptw', 'title' => 'Permits to Work', 'rows' => [
                $r('ptw_all', 'PTW (ALL)', 'W'),
                $r('hot', 'Hot Work Permits', 'W'),
            ]],
            ['key' => 'drills', 'title' => 'Drills', 'rows' => [
                $r('planned', 'Drills Planned', 'M'),
                $r('carried_out', 'Drills Carried Out', 'W'),
            ]],
            ['key' => 'training_hours', 'title' => 'Training (Hours)', 'rows' => [
                $r('safety', 'Safety', 'W'),
                $r('environment', 'Environment', 'W'),
                $r('health', 'Health', 'W'),
                $r('total', 'Total', 'C'),
            ]],
            ['key' => 'training_attendees', 'title' => 'Training (Attendees)', 'rows' => [
                $r('safety', 'Safety', 'W'),
                $r('environment', 'Environment', 'W'),
                $r('health', 'Health', 'W'),
                $r('total', 'Total', 'C'),
            ]],
            ['key' => 'medical', 'title' => 'Medical Consultation', 'rows' => [
                $r('company', 'Medical Consultation (Company)', 'W'),
                $r('contractors', 'Medical Consultation (Contractors)', 'W'),
                $r('total', 'Total', 'C'),
            ]],
            ['key' => 'worked_hours', 'title' => 'Worked Hours', 'rows' => [
                $r('company', 'Worked Hours (Company)', 'M', false),
                $r('contractors', 'Worked Hours (Contractors)', 'M', false),
                $r('total', 'Total', 'C', false),
            ]],
            ['key' => 'injuries', 'title' => 'Injuries', 'rows' => [
                $r('fac_company', 'FAC (Company)', 'R'),
                $r('fac_contractors', 'FAC (Contractors)', 'R'),
                $r('mtc_company', 'MTC (Company)', 'R'),
                $r('mtc_contractors', 'MTC (Contractors)', 'R'),
                $r('rwdc_company', 'RWDC (Company)', 'R'),
                $r('rwdc_contractors', 'RWDC (Contractors)', 'R'),
                $r('lti_company', 'LTI (Company)', 'R'),
                $r('lti_contractors', 'LTI (Contractors)', 'R'),
                $r('fat_company', 'Fat (Company)', 'R'),
                $r('fat_contractors', 'Fat (Contractors)', 'R'),
                $r('total', 'Total Injuries', 'C'),
            ]],
            ['key' => 'ltifr', 'title' => 'LTIFR', 'rows' => [
                $r('lti_count', 'No of LTIs', 'C'),
                $r('wh', 'WH', 'C', false),
                $r('ltifr', 'LTIFR', 'C', false),
                $r('severity_index', 'Severity Index', 'C', false),
            ]],
            ['key' => 'days_unfit', 'title' => 'Days Unfit for Work', 'rows' => [
                $r('company', 'Days Unfit for Work (Company)', 'R'),
                $r('contractors', 'Days Unfit for Work (Contractors)', 'R'),
                $r('total', 'Total', 'C'),
            ]],
            ['key' => 'vehicles', 'title' => 'Vehicle Accidents', 'rows' => [
                $r('company', 'Vehicles Acc (Company)', 'R'),
                $r('contractors', 'Vehicles Acc (Contractors)', 'R'),
                $r('total', 'Total', 'C'),
            ]],
            ['key' => 'spills', 'title' => 'Spills', 'rows' => [
                $r('oil_count', 'Oil Spills (Number)', 'R'),
                $r('oil_volume', 'Oil spills (Volume-Bbls)', 'R', false),
                $r('chemical_count', 'Chemical spills (Number)', 'R'),
                $r('chemical_volume', 'Chemical spills (Volume-Bbls)', 'R', false),
                $r('water_count', 'Water Leaks (Number)', 'R'),
                $r('water_volume', 'Water Leaks (Volume-Bbls)', 'R', false),
            ]],
            ['key' => 'waste', 'title' => 'Waste', 'rows' => [
                $r('hazardous', 'Hazardous Waste (T)', 'M', false),
                $r('non_hazardous', 'Non Hazardous Waste (T)', 'M', false),
            ]],
            ['key' => 'radiation', 'title' => 'Radiation', 'rows' => [
                $r('value', 'Radiation', 'M'),
            ]],
            ['key' => 'inspections', 'title' => 'Inspections', 'rows' => [
                $r('safety', 'Safety', 'M'),
                $r('environment', 'Environment', 'M'),
                $r('health', 'Health', 'M'),
                $r('total', 'Total', 'C'),
            ]],
            ['key' => 'hse_meetings', 'title' => 'HSE Meetings', 'rows' => [
                $r('hours', 'Hours', 'M', false),
                $r('attendees_company', 'Attendees (Company)', 'M'),
                $r('attendees_contractors', 'Attendees (Contractors)', 'M'),
                $r('meetings_number', 'Meetings Number', 'M'),
            ]],
            ['key' => 'ca_safety', 'title' => 'Safety Corrective Actions', 'rows' => [
                $r('issued', 'Safety Corrective Actions Issued', 'R'),
                $r('closed', 'Safety Corrective Actions Closed', 'R'),
                $r('outstanding', 'Outstanding', 'C'),
            ]],
            ['key' => 'ca_environment', 'title' => 'Environment Corrective Actions', 'rows' => [
                $r('issued', 'Environment Corrective Actions Issued', 'R'),
                $r('closed', 'Environment Corrective Actions Closed', 'R'),
                $r('outstanding', 'Outstanding', 'C'),
            ]],
            ['key' => 'ca_health', 'title' => 'Health Corrective Actions', 'rows' => [
                $r('issued', 'Health Corrective Actions Issued', 'R'),
                $r('closed', 'Health Corrective Actions Closed', 'R'),
                $r('outstanding', 'Outstanding', 'C'),
            ]],
        ];
    }

    // ---------------------------------------------------------------
    // الأرقام اليدوية: أين تُحفظ في جدول monthly_reports
    // ---------------------------------------------------------------

    /** مفتاح «القسم.السطر» ← [العمود، المفتاح داخل JSON أو null] */
    public const MANUAL = [
        'drills.planned'                     => ['drills_planned', null],
        'worked_hours.company'               => ['work_hours_company', null],
        'worked_hours.contractors'           => ['work_hours_contractors', null],
        'waste.hazardous'                    => ['waste_hazardous', null],
        'waste.non_hazardous'                => ['waste_non_hazardous', null],
        'radiation.value'                    => ['radiation', 'value'],
        'inspections.safety'                 => ['inspections', 'safety'],
        'inspections.environment'            => ['inspections', 'environment'],
        'inspections.health'                 => ['inspections', 'health'],
        'hse_meetings.hours'                 => ['hse_meetings', 'hours'],
        'hse_meetings.attendees_company'     => ['hse_meetings', 'attendees_company'],
        'hse_meetings.attendees_contractors' => ['hse_meetings', 'attendees_contractors'],
        'hse_meetings.meetings_number'       => ['hse_meetings', 'meetings_number'],
    ];

    /** الأرقام اليدوية المحفوظة: «القسم.السطر» ← رقم أو null (فارغة) */
    public static function manualValues(object $row): array
    {
        $out = [];
        foreach (self::MANUAL as $key => [$col, $sub]) {
            $v = $row->{$col} ?? null;
            if ($sub !== null) {
                $json = is_string($v) ? (json_decode($v, true) ?: []) : [];
                $v = $json[$sub] ?? null;
            }
            $out[$key] = $v === null || $v === '' ? null : (float) $v;
        }

        return $out;
    }

    /** الأعمدة التي تُحفظ من الأرقام اليدوية المرسلة */
    public static function manualColumns(array $values): array
    {
        $cols = [];
        $json = [];
        foreach (self::MANUAL as $key => [$col, $sub]) {
            $v = array_key_exists($key, $values) && $values[$key] !== null && $values[$key] !== ''
                ? $values[$key] + 0
                : null;
            if ($sub === null) {
                $cols[$col] = $v;
            } else {
                $json[$col][$sub] = $v;
            }
        }
        foreach ($json as $col => $parts) {
            $cols[$col] = json_encode($parts);
        }

        return $cols;
    }

    /** قواعد الحفظ: لا سالب، والأعداد بلا كسور (FR-62) */
    public static function rules(): array
    {
        $integer = [];
        foreach (self::schema() as $s) {
            foreach ($s['rows'] as $r) {
                $integer["{$s['key']}.{$r['key']}"] = $r['integer'];
            }
        }

        $rules = ['manual' => ['nullable', 'array']];
        foreach (array_keys(self::MANUAL) as $key) {
            $rules["manual.{$key}"] = $integer[$key]
                ? ['nullable', 'integer', 'min:0', 'max:100000000']
                : ['nullable', 'numeric', 'min:0', 'max:100000000'];
        }
        $rules['activities_summary'] = ['nullable', 'string', 'max:50000'];
        $rules['pending_issues'] = ['nullable', 'string', 'max:50000'];

        return $rules;
    }

    // ---------------------------------------------------------------
    // الأسابيع التي ينتهي أسبوعها في الشهر (FR-58) وحالة تقرير كل منها
    // ---------------------------------------------------------------

    public static function weeks(string $site, string $ym): array
    {
        $start = self::monthStart($ym);
        $end = $start->endOfMonth();

        // أول سبت في الشهر، ثم كل سبت بعده
        $sat = $start->addDays((6 - $start->dayOfWeek + 7) % 7);
        $reports = DB::table('weekly_reports')
            ->where('site_code', $site)
            ->whereDate('period_to', '>=', $start->toDateString())
            ->whereDate('period_to', '<=', $end->toDateString())
            ->get(['id', 'reference_no', 'period_from', 'period_to', 'stage'])
            ->keyBy(fn ($r) => substr((string) $r->period_to, 0, 10));

        $out = [];
        for ($d = $sat; $d->lessThanOrEqualTo($end); $d = $d->addWeek()) {
            $r = $reports[$d->toDateString()] ?? null;
            $out[] = [
                'period_from'  => $d->subDays(6)->toDateString(),
                'period_to'    => $d->toDateString(),
                'reference_no' => $r?->reference_no,
                'stage'        => $r?->stage,
                'approved'     => $r && in_array($r->stage, self::WEEKLY_APPROVED, true),
            ];
        }

        return $out;
    }

    // ---------------------------------------------------------------
    // W: مجموع التقارير الأسبوعية المعتمدة للشهر (FR-58)
    // ---------------------------------------------------------------

    public static function weeklySums(string $site, string $ym): array
    {
        $start = self::monthStart($ym);
        $rows = DB::table('weekly_reports')
            ->where('site_code', $site)
            ->whereIn('stage', self::WEEKLY_APPROVED)
            ->whereDate('period_to', '>=', $start->toDateString())
            ->whereDate('period_to', '<=', $start->endOfMonth()->toDateString())
            ->get(['work_permits', 'drills', 'training_hours', 'health']);

        $sum = [
            'ptw.ptw_all' => 0, 'ptw.hot' => 0, 'drills.carried_out' => 0,
            'training_hours.safety' => 0, 'training_hours.environment' => 0, 'training_hours.health' => 0,
            'training_attendees.safety' => 0, 'training_attendees.environment' => 0, 'training_attendees.health' => 0,
            'medical.company' => 0, 'medical.contractors' => 0,
        ];

        foreach ($rows as $w) {
            $wp = WeeklyFigures::fill('work_permits', $w->work_permits);
            foreach ($wp['types'] as $type => $v) {
                $sum['ptw.ptw_all'] += $v['total'];
                if (in_array($type, ['hot_of', 'hot_si'], true)) {
                    $sum['ptw.hot'] += $v['total'];
                }
            }

            foreach (WeeklyFigures::fill('drills', $w->drills)['main'] as $v) {
                $sum['drills.carried_out'] += $v['count'];
            }

            // ⚠️ افتراض متفق عليه: ساعات التدريب الشهرية = مجموع سطر Total Hours في الأسبوعي
            $tr = WeeklyFigures::fill('training_hours', $w->training_hours)['main'];
            foreach (['safety', 'environment', 'health'] as $d) {
                $sum["training_hours.{$d}"] += $tr['total_hours'][$d];
                $sum["training_attendees.{$d}"] += $tr['attendees'][$d];
            }

            // MOG ← Company، Contractors ← Contractors (الأقارب لا يدخلون)
            $mc = WeeklyFigures::fill('health', $w->health)['main']['medical_consultation'];
            $sum['medical.company'] += $mc['mog'];
            $sum['medical.contractors'] += $mc['contractors'];
        }

        return $sum;
    }

    // ---------------------------------------------------------------
    // R: من بلاغات الشهر التي وصلت الإدارة (FR-57)
    // ---------------------------------------------------------------

    public static function fromCases(string $site, string $ym): array
    {
        $start = self::monthStart($ym);
        $end = $start->endOfMonth();

        $cases = DB::table('cases as c')
            ->leftJoin('incident_details as i', 'i.case_id', '=', 'c.id')
            ->where('c.site_code', $site)
            ->whereIn('c.stage', self::AT_HQ)
            ->whereDate('c.event_date', '>=', $start->toDateString())
            ->whereDate('c.event_date', '<=', $end->toDateString())
            ->orderBy('c.event_date')
            ->orderBy('c.event_time')
            ->get([
                'c.id', 'c.reference_no', 'c.case_type_code', 'c.title', 'c.description',
                'c.event_date', 'c.event_time', 'c.contractor_name',
                'i.incident_type', 'i.harm_type', 'i.grade_or_class', 'i.injured_category',
                'i.lost_days', 'i.spilled_material', 'i.estimated_qty_bbl',
            ]);

        $inc = $cases->where('case_type_code', 'INC');
        $inj = $inc->where('harm_type', 'Injury');
        $cat = fn (Collection $c, string $who) => $c->where('injured_category', $who === 'company' ? 'Company' : 'Contractor');

        $out = [];
        // الإصابات بدرجاتها للشركة والمقاولين (فئة «Third party» لا تدخل؛ ملف الشركة ليس فيه إلا الاثنتان)
        foreach (['fac' => 'FAC', 'mtc' => 'MTC', 'rwdc' => 'RWDC', 'lti' => 'LTI', 'fat' => 'FAT'] as $k => $g) {
            foreach (['company', 'contractors'] as $who) {
                $out["injuries.{$k}_{$who}"] = $cat($inj->where('grade_or_class', $g), $who)->count();
            }
        }

        // أيام العجز
        foreach (['company', 'contractors'] as $who) {
            $out["days_unfit.{$who}"] = (int) $cat($inc, $who)->sum('lost_days');
        }

        // ⚠️ افتراض متفق عليه: حادث المركبة للمقاولين إذا كتب في البلاغ اسم مقاول، وإلا للشركة
        $veh = $inc->where('incident_type', 'Vehicle incident');
        $out['vehicles.contractors'] = $veh->filter(fn ($c) => trim((string) $c->contractor_name) !== '')->count();
        $out['vehicles.company'] = $veh->count() - $out['vehicles.contractors'];

        // التسربات وكمياتها (كمية الكيماويات والماء لا يطلبها نموذج الحادث FR-17)
        $oil = $inc->filter(fn ($c) => $c->incident_type === 'Oil leak'
            || ($c->incident_type === 'Environmental incident' && $c->spilled_material === 'Oil'));
        $env = fn (string $m) => $inc->where('incident_type', 'Environmental incident')->where('spilled_material', $m);
        $out['spills.oil_count'] = $oil->count();
        $out['spills.oil_volume'] = round((float) $oil->sum('estimated_qty_bbl'), 2);
        $out['spills.chemical_count'] = $env('Chemicals')->count();
        $out['spills.chemical_volume'] = null;
        $out['spills.water_count'] = $env('Water')->count();
        $out['spills.water_volume'] = null;

        // ⚠️ افتراض متفق عليه: الإجراءات التصحيحية حسب مجال البلاغ.
        // Issued = أُنشئت في الشهر، Closed = أُغلقت في الشهر، Outstanding = Issued − Closed
        foreach (['Safety' => 'ca_safety', 'Environment' => 'ca_environment', 'Health' => 'ca_health'] as $domain => $k) {
            $q = fn () => DB::table('case_actions as a')
                ->join('cases as c', 'c.id', '=', 'a.case_id')
                ->where('c.site_code', $site)
                ->whereIn('c.stage', self::AT_HQ)
                ->where('c.domain', $domain)
                ->where('a.type', 'Corrective');
            // الأوقات مخزنة بتوقيت UTC
            $out["{$k}.issued"] = $q()->whereBetween('a.created_at', [$start->utc(), $end->utc()])->count();
            $out["{$k}.closed"] = $q()->whereNotNull('a.closed_at')
                ->whereDate('a.closed_at', '>=', $start->toDateString())
                ->whereDate('a.closed_at', '<=', $end->toDateString())
                ->count();
        }

        // قائمة حوادث الشهر (INC وNM) مثل القسم 10 في الأسبوعي
        $brief = $cases->whereIn('case_type_code', ['INC', 'NM'])
            ->map(fn ($c) => [
                'reference_no' => $c->reference_no,
                'type'         => $c->case_type_code,
                'date'         => substr((string) $c->event_date, 0, 10),
                'time'         => $c->event_time ? substr((string) $c->event_time, 0, 5) : null,
                'title'        => $c->title,
                'description'  => $c->description,
            ])->values()->all();

        return [$out, $brief];
    }

    // ---------------------------------------------------------------
    // C: المجاميع وLTIFR ومؤشر الشدة (FR-61)
    // ---------------------------------------------------------------

    public static function computed(array $v): array
    {
        $n = fn (string $k) => (float) ($v[$k] ?? 0);
        $c = [];

        foreach (['training_hours', 'training_attendees', 'inspections'] as $s) {
            $c["{$s}.total"] = $n("{$s}.safety") + $n("{$s}.environment") + $n("{$s}.health");
        }
        foreach (['medical', 'worked_hours', 'days_unfit', 'vehicles'] as $s) {
            $c["{$s}.total"] = $n("{$s}.company") + $n("{$s}.contractors");
        }

        $inj = 0;
        foreach (['fac', 'mtc', 'rwdc', 'lti', 'fat'] as $g) {
            $inj += $n("injuries.{$g}_company") + $n("injuries.{$g}_contractors");
        }
        $c['injuries.total'] = $inj;

        $lti = $n('injuries.lti_company') + $n('injuries.lti_contractors');
        $wh = $c['worked_hours.total'];
        $c['ltifr.lti_count'] = $lti;
        $c['ltifr.wh'] = $wh;
        // LTIFR = عدد LTI × 1,000,000 ÷ ساعات العمل، ومؤشر الشدة = أيام العجز × 1,000 ÷ ساعات العمل
        $c['ltifr.ltifr'] = $wh > 0 ? round($lti * 1000000 / $wh, 2) : null;
        $c['ltifr.severity_index'] = $wh > 0 ? round($c['days_unfit.total'] * 1000 / $wh, 2) : null;

        foreach (['ca_safety', 'ca_environment', 'ca_health'] as $s) {
            $c["{$s}.outstanding"] = max(0, $n("{$s}.issued") - $n("{$s}.closed"));
        }

        return $c;
    }

    // ---------------------------------------------------------------
    // FR-62: لا يُرسل التقرير في هذه الحالات ← [«القسم.السطر» => رمز الخطأ]
    // ---------------------------------------------------------------

    public static function errors(array $v): array
    {
        $e = [];
        foreach (array_keys(self::MANUAL) as $key) {
            if (($v[$key] ?? null) === null) {
                $e[$key] = 'empty';
            }
        }
        if (($v['ptw.hot'] ?? 0) > ($v['ptw.ptw_all'] ?? 0)) {
            $e['ptw.hot'] = 'hot_over_total';
        }
        foreach (['safety', 'environment', 'health'] as $d) {
            $h = (float) ($v["training_hours.{$d}"] ?? 0);
            $a = (float) ($v["training_attendees.{$d}"] ?? 0);
            if (($h > 0) !== ($a > 0)) {
                $e["training_hours.{$d}"] = 'training_mismatch';
            }
        }
        $meetings = (float) ($v['hse_meetings.meetings_number'] ?? 0);
        $busy = (float) ($v['hse_meetings.hours'] ?? 0) > 0
            || (float) ($v['hse_meetings.attendees_company'] ?? 0) > 0
            || (float) ($v['hse_meetings.attendees_contractors'] ?? 0) > 0;
        if ($meetings == 0 && $busy) {
            $e['hse_meetings.meetings_number'] = 'meetings_zero';
        }

        return $e;
    }

    // ---------------------------------------------------------------
    // FR-63: أرقام لافتة تحتاج سببًا مكتوبًا ← [«القسم.السطر» => رمز التنبيه]
    // ---------------------------------------------------------------

    public static function flags(array $v, ?array $previousManual): array
    {
        $f = [];

        // رقم يدوي تغيّر أكثر من 50% عن الشهر السابق
        if ($previousManual) {
            foreach (array_keys(self::MANUAL) as $key) {
                $old = $previousManual[$key] ?? null;
                $new = $v[$key] ?? null;
                if ($old !== null && $new !== null && $old > 0 && abs($new - $old) / $old > 0.5) {
                    $f[$key] = 'changed_50';
                }
            }
        }

        // ساعات التدريب تساوي عدد الحضور (20 فأكثر)
        foreach (['safety', 'environment', 'health'] as $d) {
            $h = (float) ($v["training_hours.{$d}"] ?? 0);
            if ($h >= 20 && $h == (float) ($v["training_attendees.{$d}"] ?? 0)) {
                $f["training_hours.{$d}"] = 'hours_equal_attendees';
            }
        }

        // الاستشارات الطبية أقل من إصابات FAC وMTC في الشهر
        $fm = 0;
        foreach (['fac', 'mtc'] as $g) {
            $fm += (float) ($v["injuries.{$g}_company"] ?? 0) + (float) ($v["injuries.{$g}_contractors"] ?? 0);
        }
        if ((float) ($v['medical.total'] ?? 0) < $fm) {
            $f['medical.total'] = 'medical_below_injuries';
        }

        return $f;
    }
}