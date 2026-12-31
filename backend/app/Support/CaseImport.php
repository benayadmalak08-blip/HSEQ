<?php

namespace App\Support;

use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * UC-23 / FR-94 إلى FR-98: فحص سجل UA/UC السابق (Excel) وتحويل صفوفه إلى بلاغات.
 *
 * - الأعمدة تتربط آليًا بأسمائها (FR-94)، مهما كان ترتيبها أو الفراغات فيها، بالعربي أو الإنجليزي:
 *   سجل الشركة (HSE Unsafe Conditions, Unsafe Acts Register)، أو ملف تصدير سجل البلاغات من النظام،
 *   أو أسماء خانات البلاغ نفسها. والقيم كمان بالعربي أو الإنجليزي (وضع غير آمن = UC، مفتوح = Open…).
 * - كل صف واحد من ثلاثة: سليم، أو فيه «تصحيح مقترح» (خطأ بسيط النظام يقدر يصلحه لو الأخصائي قبل)،
 *   أو «يحتاج تصحيح يدوي» (يمنع الاستيراد، FR-96). والمكرر (نفس الرقم في النظام) يتخطّى (FR-98).
 * - الفحص على الصيغ والتواريخ ومطابقة القوائم الثابتة بس (SRS 1.4).
 * - الرقم المرجعي: {الحقل}-IMP-{سنة السجل}-{الرقم في الملف}، مثل MCX-IMP-2026-0012،
 *   ولو الملف فيه رقم مرجعي جاهز (مثل A100-UC-0001 من تصدير النظام) ينحفظ كما هو.
 *
 * عمود Risk category ما يتنقلش: النظام يحسب الخطورة من الاحتمالية × الشدة، والسجل فيه
 * Low / Medium / High بس، فما نقدروش نطلّعهم منها (افتراض لازم يتوثق في SRS).
 */
class CaseImport
{
    /**
     * اسم العمود بعد التنظيف ← البيان في البلاغ.
     * يقبل عناوين سجل الشركة (إنجليزي)، وعناوين ملف تصدير سجل البلاغات من النظام (عربي أو إنجليزي)،
     * وأسماء خانات البلاغ بالعربي. الترتيب مهم: أول اسم يطابق ياخذ العمود.
     */
    private const HEADERS = [
        'sn' => ['sn', 'no', 'serial', 'serialno', 'referenceno', 'الرقم', 'الرقمالمرجعي', 'رقمالبلاغ', 'م'],
        'date' => ['date', 'eventdate', 'التاريخ', 'تاريخالحدث'],
        'time' => ['timehrs', 'time', 'الساعة', 'ساعةالحدث', 'الوقت'],
        'site' => ['field', 'الحقل'],
        'event_site' => ['eventsite', 'الموقع'],
        'location' => ['location', 'locationinfield', 'المكانداخلالحقل', 'المكان'],
        'equipment' => ['equipmentinvolved', 'equipment', 'المعدة', 'المعدةالمعنية'],
        'type' => ['eventtype', 'type', 'النوع', 'نوعالبلاغ'],
        'domain' => ['domain', 'المجال'],
        'title' => ['title', 'العنوان'],
        'contractor' => ['contractorsname', 'contractorname', 'contractors', 'اسمالمقاول', 'المقاول'],
        'activity' => ['activity', 'النشاط'],
        'dept' => ['dept', 'department', 'eventdepartment', 'القسم', 'قسمالحدث'],
        'description' => ['briefdescription', 'description', 'الوصف'],
        'consequence' => ['potentialconsequences', 'potentialconsequence', 'potentialoutcome', 'النتيجةالمحتملة'],
        'action' => ['correctiveaction', 'correctiveactions', 'الإجراءالتصحيحي', 'الاجراءالتصحيحي'],
        'golden' => ['hsegoldenrulestopicrelatedtotheobservation', 'goldenrules', 'goldenrule', 'القاعدةالذهبية'],
        'resp' => ['responsibledepartment', 'concerneddepartment', 'الجهةالمعنية', 'القسمالمسؤول'],
        'likelihood' => ['likelihood', 'الاحتمالية'],
        'severity' => ['severity', 'الشدة'],
        'open' => ['openclose', 'openclosed', 'مفتوحمغلق'],
        'closed_on' => ['ifclosedputclosingdate', 'closingdate', 'تاريخالإقفال', 'تاريخالاقفال'],
        'due_on' => ['ifopenputestimatedclosingdate', 'estimatedclosingdate', 'موعدالإقفالالمتوقع', 'موعدالاقفالالمتوقع', 'الموعدالمتوقع'],
    ];

    /** عمود «الحالة / Status» يُستعمل للمفتوح والمغلق بس لو ما فيش عمود Open/Close (سجل الشركة فيه الاثنين) */
    private const STATUS_FALLBACK = ['status', 'الحالة'];

    private const REQUIRED = ['sn', 'date', 'type', 'description', 'open'];

    /** كلمات أسماء الأقسام في سجلات الشركة ← اسم القسم في النظام */
    private const DEPTS = [
        'maintenance' => 'الصيانة', 'maintanance' => 'الصيانة', 'maintainance' => 'الصيانة',
        'opeartion' => 'التشغيل', 'cataring' => 'التموين', 'telecom' => 'الاتصالات وتقنية المعلومات',
        'generalservice' => 'الخدمات العامة', 'generalsarvice' => 'الخدمات العامة',
        'production' => 'الإنتاج', 'operation' => 'التشغيل',
        'warehouse' => 'المخازن واللوجستيات', 'logistic' => 'المخازن واللوجستيات', 'store' => 'المخازن واللوجستيات',
        'drilling' => 'الحفر', 'marine' => 'البحرية',
        'hseq' => 'HSEQ', 'hse' => 'HSEQ',
        'engineer' => 'الهندسة', 'project' => 'المشاريع',
        'ict' => 'الاتصالات وتقنية المعلومات', 'communication' => 'الاتصالات وتقنية المعلومات',
        'security' => 'الأمن', 'geology' => 'الجيولوجيا والمكامن', 'reservoir' => 'الجيولوجيا والمكامن',
        'ccr' => 'غرفة التحكم المركزية (CCR)', 'controlroom' => 'غرفة التحكم المركزية (CCR)',
        'catering' => 'التموين', 'contractor' => 'المقاول',
    ];

    /** كلمات القواعد الذهبية في السجلات ← اسم القاعدة في النظام */
    private const RULES = [
        'fire' => 'Fire Safety', 'housekeeping' => 'House Keeping', 'excavation' => 'Excavation Safety',
        'lifting' => 'Lifting Operations', 'occupational' => 'Occupational Safety',
        'height' => 'Working at Height', 'confined' => 'Confined Space',
        'energ' => 'Energy Isolation (LOTO)', 'isolation' => 'Energy Isolation (LOTO)', 'loto' => 'Energy Isolation (LOTO)',
    ];

    private const EMPTY = ['', 'na', 'none', 'nil', '0'];

    private array $depts;   // اسم القسم ← id

    private array $rules;   // اسم القاعدة ← id

    public function __construct()
    {
        $this->depts = DB::table('departments')->where('is_active', true)->pluck('id', 'name')->all();
        $this->rules = DB::table('golden_rules')->where('is_active', true)->pluck('id', 'name')->all();
    }

    /**
     * يقرا الملف ويفحص كل صف.
     *
     * @return array{year:int, columns:array, rows:array<int, array>}
     */
    public function check(string $path, string $site): array
    {
        [$header, $map, $data] = $this->locate(XlsxReader::sheets($path));

        $missing = array_diff(self::REQUIRED, array_keys($map));
        if ($missing) {
            throw new RuntimeException('missing_columns:'.implode(',', $missing));
        }

        // سنة السجل = أكثر سنة تتكرر في عمود التاريخ (سجل الشركة سنوي)
        $years = [];
        foreach ($data as $cells) {
            $d = $this->date($cells[$map['date']] ?? null);
            if ($d) {
                $years[$d->year] = ($years[$d->year] ?? 0) + 1;
            }
        }
        arsort($years);
        $year = (int) (array_key_first($years) ?? now()->year);

        $rows = [];
        $seen = [];
        foreach ($data as $rowNo => $cells) {
            $row = $this->row($rowNo, $cells, $map, $site, $year);
            if ($row['reference_no'] !== null) {
                if (isset($seen[$row['reference_no']])) {
                    $row['errors'][] = ['field' => 'sn', 'msg' => __('import.sn_repeated', ['row' => $seen[$row['reference_no']]])];
                }
                $seen[$row['reference_no']] ??= $rowNo;
            }
            $rows[] = $row;
        }

        // FR-98: الموجود في النظام بنفس الرقم يتخطّى
        $refs = array_filter(array_column($rows, 'reference_no'));
        $exist = $refs ? DB::table('cases')->whereIn('reference_no', $refs)->pluck('reference_no')->flip()->all() : [];
        foreach ($rows as &$r) {
            $r['duplicate'] = $r['reference_no'] !== null && isset($exist[$r['reference_no']]);
            $r['status'] = $r['duplicate'] ? 'duplicate' : ($r['errors'] ? 'error' : ($r['fixes'] ? 'fix' : 'ok'));
        }
        unset($r);

        return ['year' => $year, 'header' => $header, 'columns' => $map, 'rows' => $rows];
    }

    /** يلقى صف العناوين (فيه التاريخ والنوع) في أي ورقة، ويرجّع الصفوف اللي تحته */
    private function locate(array $sheets): array
    {
        foreach ($sheets as $rows) {
            foreach (array_slice($rows, 0, 25, true) as $rowNo => $cells) {
                $map = [];
                foreach ($cells as $col => $title) {
                    $key = $this->key((string) $title);
                    foreach (self::HEADERS as $field => $aliases) {
                        if (! isset($map[$field]) && (in_array($key, $aliases, true) || ($field === 'golden' && str_contains($key, 'goldenrule')))) {
                            $map[$field] = $col;
                            break;
                        }
                    }
                }
                if (! isset($map['open'])) {
                    foreach ($cells as $col => $title) {
                        if (in_array($this->key((string) $title), self::STATUS_FALLBACK, true)) {
                            $map['open'] = $col;
                            break;
                        }
                    }
                }
                // عمود الموعد المتوقع ممكن يتكرر (سجل MCX فيه اثنين بنفس الاسم) ← ناخذو أول قيمة موجودة
                $map['due_all'] = array_keys(array_filter($cells, fn ($t) => in_array($this->key((string) $t), self::HEADERS['due_on'], true)));
                if (isset($map['date'], $map['type'])) {
                    $data = array_filter($rows, fn ($cells, $n) => $n > $rowNo
                        && trim(implode('', array_map('strval', $cells))) !== ''
                        && (isset($cells[$map['date']]) || isset($cells[$map['description'] ?? -1])), ARRAY_FILTER_USE_BOTH);

                    return [$cells, $map, $data];
                }
            }
        }

        throw new RuntimeException('no_header');
    }

    /** فحص صف واحد: القيم بعد التنظيف + الأخطاء + التصحيحات المقترحة */
    private function row(int $rowNo, array $cells, array $map, string $site, int $year): array
    {
        $raw = fn (string $f) => isset($map[$f]) ? trim((string) ($cells[$map[$f]] ?? '')) : '';
        $errors = [];
        $fixes = [];
        $v = [];

        // الرقم في الملف: رقم تسلسلي (سجل الشركة) أو رقم مرجعي جاهز (تصدير النظام، مثل A100-UC-0001)
        $sn = $raw('sn');
        $v['sn'] = ctype_digit(preg_replace('/\.0+$/', '', $sn)) ? (int) $sn : null;
        $ref = $v['sn'] === null && preg_match('/^[A-Za-z0-9]+(-[A-Za-z0-9]+)+$/', $sn) && strlen($sn) <= 30 ? $sn : null;
        if ($v['sn'] === null && $ref === null) {
            $errors[] = ['field' => 'sn', 'msg' => __('import.sn_bad')];
        }

        // الحقل في الملف (لو موجود) لازم يكون نفس الحقل المختار
        $fileSite = $raw('site');
        if ($fileSite !== '' && ! in_array($this->key($fileSite), $this->siteKeys($site), true)) {
            $errors[] = ['field' => 'site', 'msg' => __('import.site_other', ['v' => $fileSite])];
        }

        // نوع البلاغ
        $type = $this->key($raw('type'));
        $v['type'] = match (true) {
            in_array($type, ['ua', 'unsafeact', 'سلوكغيرآمن', 'تصرفغيرآمن', 'سلوكغيرامن', 'تصرفغيرامن'], true) => 'UA',
            in_array($type, ['uc', 'unsafecondition', 'وضعغيرآمن', 'وضعغيرامن', 'ظرفغيرآمن'], true) => 'UC',
            in_array($type, ['nm', 'nearmiss', 'حادثوشيك', 'شبهحادث'], true) => 'NM',
            default => null,
        };
        if ($v['type'] === null) {
            $errors[] = ['field' => 'type', 'msg' => in_array($type, ['inc', 'incident', 'accident', 'حادث', 'إصابة', 'حادثإصابة'], true)
                ? __('import.type_incident')
                : __('import.type_bad', ['v' => $raw('type') ?: '—'])];
        }

        // تاريخ الحدث: مطلوب، مش في المستقبل، ومن سنة السجل
        $date = $this->date($raw('date'));
        if (! $date) {
            $errors[] = ['field' => 'date', 'msg' => __('import.date_bad', ['v' => $raw('date') ?: '—'])];
        } elseif ($date->isAfter(now()->endOfDay())) {
            $errors[] = ['field' => 'date', 'msg' => __('import.date_future', ['v' => $date->format('d/m/Y')])];
        } elseif ($date->year !== $year) {
            $fixed = $date->setYear($year);
            if ($fixed->isAfter(now()->endOfDay())) {
                $errors[] = ['field' => 'date', 'msg' => __('import.date_year', ['v' => $date->format('d/m/Y'), 'y' => $year])];
            } else {
                $fixes[] = ['field' => 'date', 'from' => $date->format('d/m/Y'), 'to' => $fixed->format('d/m/Y'), 'msg' => __('import.fix_year', ['y' => $year])];
                $date = $fixed;
            }
        }
        $v['date'] = $date?->toDateString();
        $v['time'] = $this->time($raw('time'));

        // الوصف مطلوب، والعنوان من عموده أو من الوصف
        $v['description'] = $raw('description');
        if ($v['description'] === '') {
            $errors[] = ['field' => 'description', 'msg' => __('import.desc_missing')];
        }
        $title = $raw('title');
        $v['title'] = mb_substr(preg_replace('/\s+/u', ' ', $title !== '' ? $title : $v['description']), 0, 120);

        // المجال (اختياري): سلامة / صحة / بيئة
        $dom = $this->key($raw('domain'));
        $v['domain'] = match (true) {
            in_array($dom, ['safety', 'سلامة', 'السلامة'], true) => 'Safety',
            in_array($dom, ['health', 'صحة', 'الصحة'], true) => 'Health',
            in_array($dom, ['environment', 'بيئة', 'البيئة'], true) => 'Environment',
            default => null,
        };
        if ($v['domain'] === null && ! in_array($dom, self::EMPTY, true)) {
            $fixes[] = ['field' => 'domain', 'from' => $raw('domain'), 'to' => '—', 'msg' => __('import.fix_unknown')];
        }

        // الاحتمالية والشدة (اختيارية): من 1 لـ 5
        foreach (['likelihood', 'severity'] as $f) {
            $x = preg_replace('/\.0+$/', '', $raw($f));
            $v[$f] = ctype_digit($x) && (int) $x >= 1 && (int) $x <= 5 ? (int) $x : null;
            if ($v[$f] === null && $x !== '') {
                $fixes[] = ['field' => $f, 'from' => $raw($f), 'to' => '—', 'msg' => __('import.fix_scale')];
            }
        }

        foreach (['event_site', 'location', 'equipment', 'contractor', 'activity', 'consequence', 'action'] as $f) {
            $x = $raw($f);
            $v[$f] = in_array($this->key($x), self::EMPTY, true) ? null : mb_substr($x, 0, $f === 'consequence' || $f === 'action' ? 2000 : 255);
        }

        // القاعدة الذهبية والأقسام (قوائم ثابتة)
        $v['golden_rule_id'] = $this->lookup($raw('golden'), 'golden', $this->rules, self::RULES, $fixes);
        $v['event_department_id'] = $this->lookup($raw('dept'), 'dept', $this->depts, self::DEPTS, $fixes);
        $v['concerned_department_id'] = $this->lookup($raw('resp'), 'resp', $this->depts, self::DEPTS, $fixes);

        // مفتوح / مغلق
        $open = $this->key($raw('open'));
        $v['open'] = match (true) {
            in_array($open, ['open', 'مفتوح'], true) => true,
            in_array($open, ['close', 'closed', 'مغلق'], true) => false,
            default => null,
        };
        if ($v['open'] === null) {
            $errors[] = ['field' => 'open', 'msg' => __('import.open_bad', ['v' => $raw('open') ?: '—'])];
        }

        $closed = $this->date($raw('closed_on'));
        $due = null;
        foreach ($map['due_all'] ?? [] as $col) {
            $due ??= $this->date(trim((string) ($cells[$col] ?? '')));
        }
        $due ??= $closed;
        if ($v['open'] === false) {
            if ($closed && $date && $closed->lt($date)) {
                $try = $closed->setYear($date->year);
                if ($try->gte($date) && ! $try->isAfter(now()->endOfDay())) {
                    $fixes[] = ['field' => 'closed_on', 'from' => $closed->format('d/m/Y'), 'to' => $try->format('d/m/Y'), 'msg' => __('import.fix_closed_year')];
                    $closed = $try;
                } else {
                    $errors[] = ['field' => 'closed_on', 'msg' => __('import.closed_before', ['v' => $closed->format('d/m/Y')])];
                }
            }
        } elseif ($v['open'] === true) {
            // المفتوح يدخل سجل البلاغات بإجراء مفتوح، والإجراء يحتاج قسم وموعد ووصف
            if (! $v['concerned_department_id']) {
                $errors[] = ['field' => 'resp', 'msg' => __('import.open_needs_dept')];
            }
            if (! $due) {
                $errors[] = ['field' => 'due_on', 'msg' => __('import.open_needs_due')];
            }
            if (! $v['action']) {
                $errors[] = ['field' => 'action', 'msg' => __('import.open_needs_action')];
            }
        }
        $v['closed_on'] = $closed?->toDateString();
        $v['due_on'] = $due?->toDateString();

        return [
            'row' => $rowNo,
            'sn' => $v['sn'],
            'reference_no' => $v['sn'] !== null ? sprintf('%s-IMP-%d-%04d', $site, $year, $v['sn']) : $ref,
            'values' => $v,
            'raw' => $cells,
            'errors' => $errors,
            'fixes' => $fixes,
        ];
    }

    /**
     * يطابق قيمة مع قائمة ثابتة: مطابقة تامة ← بدون ملاحظة؛ مطابقة بكلمة ← تصحيح مقترح؛
     * ما تطابقتش ← تصحيح مقترح «يُترك فارغًا». الفارغ و N/A يقعد فارغ.
     */
    private function lookup(string $value, string $field, array $list, array $words, array &$fixes): ?int
    {
        $key = $this->key($value);
        if (in_array($key, self::EMPTY, true)) {
            return null;
        }
        foreach ($list as $name => $id) {
            if ($this->key($name) === $key || $name === $value) {
                return $id;
            }
        }
        $hits = [];   // الاسم ← [id، مكان الكلمة]، والأول في النص هو المختار
        foreach ($words as $word => $name) {
            $at = strpos($key, $word);
            if (isset($list[$name]) && $at !== false && (! isset($hits[$name]) || $at < $hits[$name][1])) {
                $hits[$name] = [$list[$name], $at];
            }
        }
        uasort($hits, fn ($a, $b) => $a[1] <=> $b[1]);
        $hits = array_map(fn ($h) => $h[0], $hits);
        foreach ($hits as $name => $id) {
            // كلمة وحدة كاملة (مثل Production أو Operations) تُعتبر مطابقة تامة
            $exact = array_filter(array_keys($words), fn ($w) => $words[$w] === $name && ($key === $w || $key === $w.'s' || $key === $w.'department'));
            if (count($hits) === 1 && $exact) {
                return $id;
            }
            $fixes[] = ['field' => $field, 'from' => $value, 'to' => $name,
                'msg' => count($hits) > 1 ? __('import.fix_many') : __('import.fix_match')];

            return $id;
        }
        $fixes[] = ['field' => $field, 'from' => $value, 'to' => '—', 'msg' => __('import.fix_unknown')];

        return null;
    }

    /** ينشئ البلاغات من الصفوف السليمة (المكررة تتخطّى). يرجّع عدد اللي انضافو */
    public function import(array $checked, string $site, int $userId, string $fileName): array
    {
        $rows = array_values(array_filter($checked['rows'], fn ($r) => ! $r['duplicate']));

        return DB::transaction(function () use ($rows, $site, $userId, $fileName, $checked) {
            $fileId = DB::table('import_files')->insertGetId(TableRow::make('import_files', [
                'user_id' => $userId, 'file_name' => mb_substr($fileName, 0, 255),
                'imported_at' => now(), 'row_count' => count($rows),
            ]));

            $open = 0;
            foreach ($rows as $r) {
                $v = $r['values'];
                $caseId = DB::table('cases')->insertGetId(TableRow::make('cases', [
                    'reference_no' => $r['reference_no'],
                    'site_code' => $site,
                    'case_type_code' => $v['type'],
                    'golden_rule_id' => $v['golden_rule_id'],
                    'concerned_department_id' => $v['concerned_department_id'],
                    'event_department_id' => $v['event_department_id'],
                    'created_by' => null,
                    'import_file_id' => $fileId,
                    'title' => $v['title'],
                    'description' => $v['description'],
                    'event_date' => $v['date'],
                    'event_time' => $v['time'],
                    'event_site' => $v['event_site'],
                    'location' => $v['location'],
                    'equipment' => $v['equipment'],
                    'activity' => $v['activity'],
                    'contractor_name' => $v['contractor'],
                    'potential_outcome' => $v['consequence'],
                    'domain' => $v['domain'],
                    'likelihood' => $v['likelihood'],
                    'severity' => $v['severity'],
                    'stage' => $v['open'] ? 'InExecution' : 'Closed',
                    'requires_actions' => (bool) ($v['action'] && $v['concerned_department_id']),
                    'is_imported' => true,
                    'is_archived' => ! $v['open'],   // FR-97 / BR-09: المغلق للأرشيف مباشرة
                ]));

                // الإجراء التصحيحي من عمود Corrective Action
                if ($v['action'] && $v['concerned_department_id']) {
                    DB::table('case_actions')->insert(TableRow::make('case_actions', [
                        'case_id' => $caseId,
                        'department_id' => $v['concerned_department_id'],
                        'description' => $v['action'],
                        'type' => 'Corrective',
                        'due_date' => $v['open'] ? $v['due_on'] : ($v['closed_on'] ?? $v['date']),
                        'closure_stage' => $v['open'] ? 'NotSubmitted' : 'Closed',
                        'closed_at' => $v['open'] ? null : $v['closed_on'],
                    ]));
                }
                $open += $v['open'] ? 1 : 0;
            }

            $skipped = count($checked['rows']) - count($rows);
            DB::table('audit_logs')->insert([
                'user_id' => $userId,
                'description' => 'استيراد سجل Excel «'.mb_substr($fileName, 0, 120)."» لحقل {$site}: ".count($rows).' بلاغ (المفتوح '.$open.')، وتخطّي '.$skipped.' مكرر',
                'is_automatic' => false,
                'at' => now(),
            ]);

            return ['created' => count($rows), 'open' => $open, 'closed' => count($rows) - $open, 'skipped' => $skipped];
        });
    }

    // ---------------------------------------------------------------

    /** رمز الحقل واسمه بعد التنظيف (للمقارنة مع عمود «الحقل» في الملف) */
    private function siteKeys(string $site): array
    {
        static $cache = [];

        return $cache[$site] ??= array_map(fn ($x) => $this->key((string) $x),
            [$site, (string) DB::table('sites')->where('code', $site)->value('name')]);
    }

    /** تنظيف للمقارنة: حروف وأرقام بس، صغيرة */
    private function key(string $s): string
    {
        return preg_replace('/[^a-z0-9\x{0600}-\x{06FF}]/u', '', mb_strtolower($s));
    }

    /** تاريخ من رقم Excel التسلسلي أو نص (اليوم قبل الشهر كما في ليبيا) */
    private function date(?string $s): ?CarbonImmutable
    {
        $s = trim((string) $s);
        if ($s === '' || in_array($this->key($s), self::EMPTY, true)) {
            return null;
        }
        if (is_numeric($s)) {
            $n = (float) $s;
            if ($n < 20000 || $n > 80000) {   // 1954–2119 بس
                return null;
            }

            return CarbonImmutable::create(1899, 12, 30)->addDays((int) floor($n));
        }
        foreach (['d/m/Y', 'd-m-Y', 'd.m.Y', 'Y-m-d', 'd/m/y', 'd-m-y', 'j-M-y', 'j-M-Y', 'd M Y', 'Y/m/d'] as $f) {
            try {
                $d = CarbonImmutable::createFromFormat('!'.$f, $s);
            } catch (\Throwable) {
                continue;
            }
            if ($d && $d->format($f) === $s) {
                return $d;
            }
        }

        return null;
    }

    /** الساعة: كسر يوم من Excel، أو نص مثل 9:00AM و 14:30 ← HH:MM، والغلط يتجاهل (اختياري) */
    private function time(string $s): ?string
    {
        if ($s === '') {
            return null;
        }
        if (is_numeric($s)) {
            $f = fmod((float) $s, 1);
            $m = (int) round($f * 1440);

            return $m > 0 && $m < 1440 ? sprintf('%02d:%02d', intdiv($m, 60), $m % 60) : null;
        }
        if (preg_match('/^(\d{1,2})[:.](\d{2})(?::\d{2})?\s*([ap])?\.?m?\.?$/i', $s, $m)) {
            $h = (int) $m[1];
            if (! empty($m[3])) {
                $h = strtolower($m[3]) === 'p' ? ($h % 12) + 12 : $h % 12;
            }

            return $h < 24 && (int) $m[2] < 60 ? sprintf('%02d:%s', $h, $m[2]) : null;
        }

        return null;
    }
}