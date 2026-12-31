<?php

namespace App\Support;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * FR-102 / BR-09: الأرشفة السنوية — نقل البلاغات والتقارير المغلقة حتى سنة معيّنة إلى الأرشيف.
 * لا يُؤرشف أي عنصر مفتوح، والمحادثات والمسارات تبقى مربوطة بالعنصر نفسه.
 * يستعملها الأمر hseq:archive-year (الجدولة يوم 1 يناير) وشاشة مدير النظام (UC-60) لعرض المنتظر.
 */
class YearArchive
{
    /** النوع في المسار ← الجدول */
    public const TABLES = [
        'case'           => 'cases',
        'weekly_report'  => 'weekly_reports',
        'monthly_report' => 'monthly_reports',
    ];

    /** أرقام العناصر المغلقة حتى نهاية السنة واللي لسه ما تأرشفتش، لكل جدول */
    public static function candidates(int $year): array
    {
        $out = [];
        $end = ($year + 1).'-01-01 00:00:00';   // قبل أول يوم في السنة اللي بعدها (يشتغل على MySQL و SQLite)

        foreach (self::TABLES as $type => $table) {
            // وقت الإغلاق = آخر انتقال إلى «مغلق» في المسار
            $closedAt = DB::table('stage_transitions')
                ->selectRaw('subject_id, MAX(`at`) as closed_at')
                ->where('subject_type', $type)
                ->where('to_stage', 'Closed')
                ->groupBy('subject_id');

            $out[$table] = DB::table("{$table} as t")
                ->leftJoinSub($closedAt, 'st', 'st.subject_id', '=', 't.id')
                ->where('t.stage', 'Closed')
                ->where('t.is_archived', false)
                ->whereRaw('COALESCE(st.closed_at, t.updated_at) < ?', [$end])
                ->pluck('t.id')
                ->all();
        }

        return $out;
    }

    /** ينفّذ الأرشفة ويسجّل نتيجتها. يرجّع العدد لكل جدول والمجموع */
    public static function run(int $year, bool $automatic = true): array
    {
        $counts = [];
        foreach (self::candidates($year) as $table => $ids) {
            if ($ids) {
                DB::table($table)->whereIn('id', $ids)->update(['is_archived' => true]);
            }
            $counts[$table] = count($ids);
        }
        $total = array_sum($counts);

        // نتيجة الأرشفة لمدير النظام (UC-60): التاريخ وعدد العناصر
        if (Schema::hasTable('archive_runs')) {
            DB::table('archive_runs')->insert([
                'year' => $year,
                'cases' => $counts['cases'],
                'weekly_reports' => $counts['weekly_reports'],
                'monthly_reports' => $counts['monthly_reports'],
                'total' => $total,
                'is_automatic' => $automatic,
                'ran_at' => now(),
            ]);
        }
        DB::table('audit_logs')->insert([
            'user_id'      => null,
            'description'  => "الأرشفة السنوية: نُقل {$total} عنصرًا مغلقًا حتى سنة {$year} إلى الأرشيف",
            'is_automatic' => true,
            'at'           => now(),
        ]);

        return $counts + ['total' => $total];
    }
}