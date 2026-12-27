<?php

namespace App\Support;

use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * سجل تعديلات البلاغ (FR-28، UC-62 خطوة 5):
 * لقطة قبل التعديل وبعده من قاعدة البيانات نفسها، ثم سطر لكل بيان تغيّر:
 * القيمة السابقة والجديدة، ومن عدّل، ومتى.
 * يستخدمه تعديل المنسق (EditSiteCaseController) وإعادة إرسال الأخصائي للمُرجَع (ResubmitCaseController).
 */
class CaseEditLog
{
    /** البيانات المتابَعة (أعمدة جدول cases) */
    public const FIELDS = [
        'title', 'description', 'domain', 'event_date', 'event_time', 'event_site', 'location',
        'latitude', 'longitude', 'equipment', 'activity', 'contractor_name',
        'potential_outcome', 'immediate_action', 'likelihood', 'severity',
        'golden_rule_id', 'concerned_department_id', 'event_department_id',
    ];

    /** لقطة البلاغ الآن: البيانات + الإجراءات + تفاصيل الحادث + عدد الصور (نصوص موحّدة) */
    public static function snapshot(int $caseId): array
    {
        $c = DB::table('cases')->find($caseId);
        $snap = [];
        foreach (self::FIELDS as $f) {
            $snap[$f] = self::norm($c->{$f} ?? null);
        }

        // الإجراءات: النوع | الإدارة المسؤولة | الموعد | الوصف
        $snap['actions'] = self::norm(DB::table('case_actions as a')
            ->leftJoin('departments as d', 'd.id', '=', 'a.department_id')
            ->where('a.case_id', $caseId)->orderBy('a.id')
            ->get(['a.type', 'd.name as department', 'a.due_date', 'a.description'])
            ->map(fn ($a) => implode(' | ', [$a->type, $a->department, substr((string) $a->due_date, 0, 10), $a->description]))
            ->implode("\n"));

        // تفاصيل الحادث (INC فقط)
        $inc = (array) (DB::table('incident_details')->where('case_id', $caseId)->first() ?? []);
        unset($inc['id'], $inc['case_id'], $inc['created_at'], $inc['updated_at']);
        ksort($inc);
        $snap['incident'] = $inc ? self::norm(json_encode(array_map(fn ($v) => self::norm($v), $inc), JSON_UNESCAPED_UNICODE)) : null;

        $snap['photos'] = (string) DB::table('case_photos')->where('case_id', $caseId)->count();

        return $snap;
    }

    /** يسجّل الفرق بين اللقطتين، ويرجع عدد التعديلات */
    public static function record(int $caseId, int $userId, array $before, array $after): int
    {
        $n = 0;
        foreach ($after as $field => $new) {
            $old = $before[$field] ?? null;
            if ($old === $new) {
                continue;
            }
            DB::table('case_edits')->insert([
                'case_id'    => $caseId,
                'user_id'    => $userId,
                'field'      => $field,
                'old_value'  => $old,
                'new_value'  => $new,
                'reason'     => null,
                'edited_at'  => now(),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
            $n++;
        }

        return $n;
    }

    /** سجل تعديلات البلاغ للعرض: الأحدث أولًا، مع اسم من عدّل */
    public static function forCase(int $caseId): Collection
    {
        // أسماء القوائم بدل أرقامها (القاعدة الذهبية والإدارات)
        $names = fn (string $table) => DB::table($table)->pluck('name', 'id');
        $lookup = [
            'golden_rule_id'          => $names('golden_rules'),
            'concerned_department_id' => $names('departments'),
            'event_department_id'     => $names('departments'),
        ];
        $label = fn ($field, $v) => $v !== null && isset($lookup[$field]) ? ($lookup[$field][$v] ?? $v) : $v;

        return DB::table('case_edits as e')
            ->leftJoin('users as u', 'u.id', '=', 'e.user_id')
            ->where('e.case_id', $caseId)
            ->orderByDesc('e.id')
            ->get(['e.id', 'e.field', 'e.old_value', 'e.new_value', 'e.reason', 'e.edited_at', 'u.name as user', 'u.role'])
            ->map(fn ($e) => [
                'id'        => $e->id,
                'field'     => $e->field,
                'old_value' => $label($e->field, $e->old_value),
                'new_value' => $label($e->field, $e->new_value),
                'reason'    => $e->reason,
                'edited_at' => $e->edited_at,
                'user'      => $e->user,
                'role'      => $e->role,
            ]);
    }

    /** نص موحّد للمقارنة: بلا فراغات زائدة، والتاريخ والوقت والأرقام بلا فروق شكلية */
    private static function norm($v): ?string
    {
        if ($v === null) {
            return null;
        }
        $s = trim((string) $v);
        if ($s === '') {
            return null;
        }
        if (preg_match('/^\d{4}-\d{2}-\d{2}( 00:00:00)?$/', $s)) {
            return substr($s, 0, 10);
        }
        if (preg_match('/^\d{2}:\d{2}(:\d{2})?$/', $s)) {
            return substr($s, 0, 5);
        }
        if (is_numeric($s)) {
            return rtrim(rtrim(number_format((float) $s, 7, '.', ''), '0'), '.');
        }

        return $s;
    }
}