<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// FR-102 / BR-09: نقل البلاغات والتقارير المغلقة في السنة السابقة إلى الأرشيف
// المنطق كله في App\Support\YearArchive، والنتيجة تنحفظ في archive_runs لشاشة مدير النظام (UC-60)
Artisan::command('hseq:archive-year {--year= : سنة الإغلاق (الافتراضي: السنة السابقة)} {--manual : تشغيل يدوي مش من الجدولة}', function () {
    $year = (int) ($this->option('year') ?: now()->subYear()->year);
    $res = \App\Support\YearArchive::run($year, ! $this->option('manual'));

    foreach (\App\Support\YearArchive::TABLES as $table) {
        $this->line("{$table}: {$res[$table]}");
    }
    $this->info("تمت الأرشفة: {$res['total']} عنصرًا.");
})->purpose('FR-102: أرشفة البلاغات والتقارير المغلقة في السنة السابقة');

// يوم 1 يناير من كل سنة
Schedule::command('hseq:archive-year')->yearlyOn(1, 1, '00:10');