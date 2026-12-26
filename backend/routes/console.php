<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// FR-102 / BR-09: نقل البلاغات والتقارير المغلقة في السنة السابقة إلى الأرشيف
// لا يُؤرشف أي عنصر مفتوح؛ المحادثات والمسارات تبقى مربوطة بالعنصر نفسه
Artisan::command('hseq:archive-year {--year= : سنة الإغلاق (الافتراضي: السنة السابقة)}', function () {
    $year = (int) ($this->option('year') ?: now()->subYear()->year);
    $total = 0;

    $tables = [
        'case'           => 'cases',
        'weekly_report'  => 'weekly_reports',
        'monthly_report' => 'monthly_reports',
    ];

    foreach ($tables as $type => $table) {
        // وقت الإغلاق = آخر انتقال إلى «مغلق» في المسار
        $closedAt = DB::table('stage_transitions')
            ->selectRaw('subject_id, MAX(`at`) as closed_at')
            ->where('subject_type', $type)
            ->where('to_stage', 'Closed')
            ->groupBy('subject_id');

        $ids = DB::table("{$table} as t")
            ->leftJoinSub($closedAt, 'st', 'st.subject_id', '=', 't.id')
            ->where('t.stage', 'Closed')
            ->where('t.is_archived', false)
            ->whereRaw('YEAR(COALESCE(st.closed_at, t.updated_at)) <= ?', [$year])
            ->pluck('t.id');

        if ($ids->isNotEmpty()) {
            DB::table($table)->whereIn('id', $ids)->update(['is_archived' => true]);
        }

        $this->line("{$table}: {$ids->count()}");
        $total += $ids->count();
    }

    // نتيجة الأرشفة لمدير النظام (UC-60): التاريخ وعدد العناصر
    DB::table('audit_logs')->insert([
        'user_id'      => null,
        'description'  => "الأرشفة السنوية: نُقل {$total} عنصرًا مغلقًا حتى سنة {$year} إلى الأرشيف",
        'is_automatic' => true,
        'at'           => now(),
    ]);

    $this->info("تمت الأرشفة: {$total} عنصرًا.");
})->purpose('FR-102: أرشفة البلاغات والتقارير المغلقة في السنة السابقة');

// يوم 1 يناير من كل سنة
Schedule::command('hseq:archive-year')->yearlyOn(1, 1, '00:10');