<?php

namespace App\Support;

use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * أقسام التقرير الأسبوعي للحقل بنفس نموذج الشركة وترتيبه
 * (HSE Weekly Summary Activities Report)، وتعبئته الآلية من البلاغات (FR-47، FR-48).
 *
 * - الأقسام اليدوية (2، 4، 5، 6، 7) تُحفظ JSON في أعمدتها بجدول weekly_reports.
 * - القسم 8 صفوف في جدول equipment_out_of_service.
 * - القسم 9 (الأنشطة) نص إلزامي عند الإرسال (FR-49).
 * - الأقسام 1 و3 و10 مشتقة من البلاغات التي وصلت الإدارة، ولا تُحفظ.
 */
class WeeklyFigures
{
    public const TZ = 'Africa/Tripoli';

    // البلاغ «وصل إلى الإدارة» إذا تجاوز مراجعة منسق HSEQ – الحقل (FR-48)
    public const AT_HQ = ['HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'InExecution', 'Closed'];

    // القسم 9: أجزاء الأنشطة كما في نموذج الشركة
    public const ACTIVITY_PARTS = [
        'safety'      => 'Safety section activities',
        'environment' => 'Environment section activities',
        'fire'        => 'Fire section activities',
    ];

    // ---------------------------------------------------------------
    // الأسبوع: من الأحد إلى السبت، والموعد اليوم التالي لنهايته (FR-131)
    // ---------------------------------------------------------------

    public static function weekStart(CarbonImmutable $d): CarbonImmutable
    {
        $d = $d->setTimezone(self::TZ)->startOfDay();

        return $d->subDays($d->dayOfWeek); // dayOfWeek: الأحد = 0
    }

    public static function dueDate(CarbonImmutable $from): CarbonImmutable
    {
        return $from->addDays(7); // الأحد التالي
    }

    public static function isLate(CarbonImmutable $from): bool
    {
        return CarbonImmutable::now(self::TZ)->greaterThan(self::dueDate($from)->endOfDay());
    }
    
    /**
     * رقم الأسبوع في السنة.
     * ⚠️ افتراض (لم تؤكده الشركة بعد): الأسبوع 1 هو الأسبوع (الأحد–السبت) الذي فيه 1 يناير،
     * والسنة هي سنة يوم السبت (نهاية الأسبوع). مثال: 20/12–26/12/2026 ← الأسبوع 52 من 2026.
     * @return array{0:int,1:int} [رقم الأسبوع، السنة]
     */
    public static function weekNumber(CarbonImmutable $from): array
    {
        $year = $from->addDays(6)->year;
        $first = self::weekStart(CarbonImmutable::create($year, 1, 1, 0, 0, 0, self::TZ));

        return [intdiv((int) $first->diffInDays($from), 7) + 1, $year];
    }

    /** الرقم المرجعي كما في النموذج الأولي (الشكل 3.3-11): MCX-W05-2026 */
    public static function reference(string $site, CarbonImmutable $from): string
    {
        [$no, $year] = self::weekNumber($from);

        return sprintf('%s-W%02d-%d', $site, $no, $year);
    }

    /**
     * حالة التقرير لفلاتر القائمة (كل تقرير في حالة واحدة فقط):
     * returned مُرجع ← late متأخر ← draft مسودة ← sent مُرسل
     */
    public static function status(object $row): string
    {
        if ($row->stage !== 'Draft') {
            return 'sent';
        }
        if (trim((string) $row->return_reason) !== '') {
            return 'returned';
        }

        return self::isLate(CarbonImmutable::parse($row->period_from, self::TZ)) ? 'late' : 'draft';
    }

    // ---------------------------------------------------------------
    // الأقسام اليدوية: الأسماء من نموذج الشركة حرفيًا
    // ---------------------------------------------------------------

    public static function schema(): array
    {
        $count = ['count' => 'N°'];

        return [
            'health' => [
                'no' => 2, 'title' => 'Health',
                'tables' => [[
                    'key' => 'main', 'title' => null, 'row_total' => true, 'col_total' => false,
                    'rows' => [
                        'medical_consultation'   => 'Medical Consultation',
                        'absent_general_illness' => 'No Absent Employees due to General illness',
                        'total_rest_period'      => 'Total Rest Period',
                        'xray'                   => 'X-Ray',
                        'ecg'                    => 'ECG',
                        'us_echo'                => 'US & Echo',
                        'others'                 => 'Others',
                    ],
                    'cols' => ['mog' => 'MOG', 'contractors' => 'Contractors', 'relatives' => 'Other (Relatives)'],
                ]],
            ],
            'training_hours' => [
                'no' => 4, 'title' => 'Training Hours',
                'tables' => [[
                    'key' => 'main', 'title' => null, 'row_total' => false, 'col_total' => false,
                    'rows' => [
                        'training_hours' => 'Training Hours',
                        'attendees'      => 'N° Attendees',
                        'total_hours'    => 'Total Hours',
                    ],
                    'cols' => ['safety' => 'Safety', 'environment' => 'Environment', 'health' => 'Health'],
                ]],
            ],
            'drills' => [
                'no' => 5, 'title' => 'Drills',
                'tables' => [[
                    'key' => 'main', 'title' => null, 'row_total' => false, 'col_total' => false,
                    'rows' => [
                        'aviation'          => 'Aviation',
                        'evacuations'       => 'Evacuations',
                        'gas_releases'      => 'Gas Releases',
                        'medevac'           => 'MEDEVAC',
                        'oil_spill'         => 'Oil Spill',
                        'chemical_spill'    => 'Chemical Spill',
                        'fire_rescue'       => 'Fire & Rescue',
                        'injured_personnel' => 'Injured Personnel',
                    ],
                    'cols' => $count,
                ]],
            ],
            'certificates' => [
                'no' => 6, 'title' => 'Certification issued',
                'tables' => [[
                    'key' => 'main', 'title' => null, 'row_total' => false, 'col_total' => false,
                    'rows' => [
                        'psvs'                 => 'PSVs',
                        'vessels'              => 'Vessels',
                        'lifting_equipment'    => 'Lifting equipment',
                        'lifesaving_equipment' => 'Lifesaving equipment',
                    ],
                    'cols' => $count,
                ]],
            ],
            'work_permits' => [
                'no' => 7, 'title' => 'Work Permit',
                'tables' => [
                    [
                        'key' => 'types', 'title' => 'Type of work Permit', 'row_total' => false, 'col_total' => true,
                        'rows' => [
                            'hot_of'      => 'Hot Permit (OF)',
                            'hot_si'      => 'Hot Permit (SI)',
                            'cold_hr'     => 'Cold Permit (HR)',
                            'cold_lr'     => 'Cold Permit (LR)',
                            'excavation'  => 'Excavation Permit',
                            'radiography' => 'Radiography Permit',
                            'diving'      => 'Diving permit',
                        ],
                        'cols' => ['total' => 'Total'],
                    ],
                    [
                        'key' => 'attachments', 'title' => 'Attached Document', 'row_total' => false, 'col_total' => false,
                        'rows' => [
                            'confined_entry'  => 'Confined Entry',
                            'isolation'       => 'Isolation',
                            'gas_test'        => 'Gas Test',
                            'well_handover'   => 'Well handover',
                            'fire_license'    => 'Fire License',
                            'risk_assessment' => 'Risk Assessment attached',
                            'tbt'             => 'TBT',
                        ],
                        'cols' => ['total' => 'Total'],
                    ],
                ],
            ],
        ];
    }

    /** الشكل الذي يُرسل للتطبيق: القوائم مرتبة [{key,label}] حتى لا يضيع الترتيب */
    public static function schemaForApp(): array
    {
        $kv = fn (array $a) => array_map(fn ($k, $v) => ['key' => $k, 'label' => $v], array_keys($a), $a);
        $out = [];
        foreach (self::schema() as $key => $s) {
            $out[] = [
                'key'    => $key,
                'no'     => $s['no'],
                'title'  => $s['title'],
                'tables' => array_map(fn ($t) => [
                    'key'       => $t['key'],
                    'title'     => $t['title'],
                    'row_total' => $t['row_total'],
                    'col_total' => $t['col_total'],
                    'rows'      => $kv($t['rows']),
                    'cols'      => $kv($t['cols']),
                ], $s['tables']),
            ];
        }

        return [
            'sections'       => $out,
            'activity_parts' => $kv(self::ACTIVITY_PARTS),
        ];
    }

    /** قيم القسم كاملة (الناقص = 0)، من المحفوظ أو من المرسل */
    public static function fill(string $section, mixed $stored): array
    {
        $stored = is_string($stored) ? (json_decode($stored, true) ?: []) : (is_array($stored) ? $stored : []);
        $out = [];
        foreach (self::schema()[$section]['tables'] as $t) {
            foreach ($t['rows'] as $r => $_) {
                foreach ($t['cols'] as $c => $__) {
                    $out[$t['key']][$r][$c] = (int) ($stored[$t['key']][$r][$c] ?? 0);
                }
            }
        }

        return $out;
    }

    public static function fillActivities(mixed $stored): array
    {
        $stored = is_string($stored) ? (json_decode($stored, true) ?: []) : (is_array($stored) ? $stored : []);
        $out = [];
        foreach (self::ACTIVITY_PARTS as $k => $_) {
            $out[$k] = (string) ($stored[$k] ?? '');
        }

        return $out;
    }

    public static function activitiesEmpty(array $a): bool
    {
        foreach ($a as $v) {
            if (trim((string) $v) !== '') {
                return false;
            }
        }

        return true;
    }

    /** الأعمدة عند الإنشاء: كل الأرقام أصفار */
    public static function emptyColumns(): array
    {
        $cols = [];
        foreach (array_keys(self::schema()) as $s) {
            $cols[$s] = json_encode(self::fill($s, []));
        }
        $cols['activities'] = json_encode(self::fillActivities([]), JSON_UNESCAPED_UNICODE);

        return $cols;
    }

    /** قواعد التحقق للحفظ (أرقام صحيحة غير سالبة، والمعدات) */
    public static function rules(): array
    {
        $rules = [];
        foreach (self::schema() as $s => $def) {
            foreach ($def['tables'] as $t) {
                foreach ($t['rows'] as $r => $_) {
                    foreach ($t['cols'] as $c => $__) {
                        $rules["{$s}.{$t['key']}.{$r}.{$c}"] = ['nullable', 'integer', 'min:0', 'max:1000000'];
                    }
                }
            }
        }
        foreach (self::ACTIVITY_PARTS as $k => $_) {
            $rules["activities.{$k}"] = ['nullable', 'string', 'max:20000'];
        }
        $rules['equipment'] = ['nullable', 'array', 'max:100'];
        $rules['equipment.*.description'] = ['required', 'string', 'max:255'];
        $rules['equipment.*.out_of_service_date'] = ['required', 'date_format:Y-m-d'];
        $rules['equipment.*.remarks'] = ['required', 'string', 'max:5000'];

        return $rules;
    }

    // ---------------------------------------------------------------
    // الأقسام 1 و3 و10: من بلاغات الحقل في الأسبوع التي وصلت الإدارة
    // ---------------------------------------------------------------

    public static function auto(string $site, CarbonImmutable $from, CarbonImmutable $to): array
    {
        $cases = DB::table('cases as c')
            ->leftJoin('incident_details as i', 'i.case_id', '=', 'c.id')
            ->where('c.site_code', $site)
            ->whereIn('c.stage', self::AT_HQ)
            ->whereDate('c.event_date', '>=', $from->toDateString())
            ->whereDate('c.event_date', '<=', $to->toDateString())
            ->orderBy('c.event_date')
            ->orderBy('c.event_time')
            ->get([
                'c.reference_no', 'c.case_type_code', 'c.title', 'c.description',
                'c.event_date', 'c.event_time',
                'i.incident_type', 'i.harm_type', 'i.grade_or_class',
                'i.spilled_material', 'i.estimated_qty_bbl', 'i.gas_qty_mmscf',
            ]);

        return [
            'statistics'      => self::statistics($cases),
            'environment'     => self::environment($cases),
            'incidents_brief' => self::brief($cases),
        ];
    }

        private static function statistics(Collection $cases): array
    {
        $inc = $cases->where('case_type_code', 'INC');
        $type = fn (string $t) => $inc->where('incident_type', $t)->count();
        $grade = fn (string $g) => $inc->where('harm_type', 'Injury')->where('grade_or_class', $g)->count();
        $obs = fn (string $t) => $cases->where('case_type_code', $t)->count();
        $row = fn (string $k, string $label, int $v) => ['key' => $k, 'label' => $label, 'value' => $v];

        return [
            'incidents' => [
                $row('fire', 'Fire', $type('Fire')),
                $row('vehicle', 'Vehicle incident', $type('Vehicle incident')),
                $row('property_damage', 'Property Damage', $type('Property Damage')),
                $row('lifting', 'Lifting incident', $type('Lifting incident')),
                $row('environmental', 'Environmental incident', $type('Environmental incident')),
                $row('oil_leak', 'Oil leak', $type('Oil leak')),
                $row('gas_leak', 'Gas leak', $type('Gas leak')),
            ],
            'accidents' => [
                $row('lti', 'LTI', $grade('LTI')),
                $row('rwdc', 'RWDC', $grade('RWDC')),
                $row('mtc', 'MTC', $grade('MTC')),
                $row('fac', 'FAC', $grade('FAC')),
                $row('fat', 'FAT', $grade('FAT')),
                $row('medvac', 'MEDVAC', $type('MEDVAC')),
                $row('others', 'Others', $type('Others')),
            ],
            'observations' => [
                $row('uc', 'Unsafe condition', $obs('UC')),
                $row('ua', 'Unsafe Act', $obs('UA')),
                $row('nm', 'Near miss', $obs('NM')),
            ],
            
        ];
    }

    private static function environment(Collection $cases): array
    {
        $inc = $cases->where('case_type_code', 'INC');
        $env = fn (string $m) => $inc->where('incident_type', 'Environmental incident')->where('spilled_material', $m);

        $oil = $inc->filter(fn ($c) => $c->incident_type === 'Oil leak'
            || ($c->incident_type === 'Environmental incident' && $c->spilled_material === 'Oil'));
        $gas = $inc->where('incident_type', 'Gas leak');

        // كمية المواد الكيماوية والماء لا يطلبها نموذج الحادث (FR-17)، فتظهر «—»
        return [
            ['key' => 'oil_count', 'label' => 'N° Oil Spills', 'value' => $oil->count()],
            ['key' => 'oil_volume', 'label' => 'Volume (bbl)', 'value' => round((float) $oil->sum('estimated_qty_bbl'), 2)],
            ['key' => 'chemical_count', 'label' => 'N° Chemical Spills', 'value' => $env('Chemicals')->count()],
            ['key' => 'chemical_volume', 'label' => 'Volume', 'value' => null],
            ['key' => 'gas_count', 'label' => 'N° Gas Release', 'value' => $gas->count()],
            ['key' => 'gas_quantity', 'label' => 'Quantity (MMSCF)', 'value' => round((float) $gas->sum('gas_qty_mmscf'), 3)],
            ['key' => 'water_count', 'label' => 'N°. Water Spill', 'value' => $env('Water')->count()],
            ['key' => 'water_quantity', 'label' => 'Quantity (bbl)', 'value' => null],
        ];
    }

    private static function brief(Collection $cases): array
    {
        return $cases->whereIn('case_type_code', ['INC', 'NM'])
            ->map(fn ($c) => [
                'reference_no' => $c->reference_no,
                'type'         => $c->case_type_code,
                'date'         => substr((string) $c->event_date, 0, 10),
                'time'         => $c->event_time ? substr((string) $c->event_time, 0, 5) : null,
                'title'        => $c->title,
                'description'  => $c->description,
            ])
            ->values()
            ->all();
    }
}