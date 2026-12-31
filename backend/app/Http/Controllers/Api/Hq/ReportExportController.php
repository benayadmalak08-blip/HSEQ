<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\DocxRtl;
use App\Support\Label;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Log;
use Mpdf\Mpdf;
use Mpdf\Output\Destination;
use PhpOffice\PhpWord\IOFactory;
use PhpOffice\PhpWord\PhpWord;
use PhpOffice\PhpWord\Settings;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Throwable;

/**
 * UC-18 / FR-53: تصدير التقرير الأسبوعي أو الشهري بصيغتي Word (.docx بـ PhpWord) و PDF (بـ mPDF).
 * GET /hq/reports/{weekly_report|monthly_report}/{id}/export?format=docx|pdf&lang=ar|en
 *
 * - في أي مرحلة، والملف يذكر المرحلة الحالية.
 * - بترتيب نموذج الشركة: MOG-HSEQ-Weekly للأسبوعي، وبنود Site HSE Monthly Figures للشهري.
 * - 2أ: لو تعذّر إنشاء PDF ← رسالة تقترح Word (422، pdf_failed).
 * - لا يتغيّر شيء في التقرير، ويُكتب التصدير في سجل التدقيق.
 * - اللغة: ?lang=ar|en (يختارها المستخدم في نافذة التصدير). العربي من اليمين لليسار،
 *   والعناوين من lang/{ar,en}/report.php وأسماء البنود من lang/ar/labels.php. اللي كتبه المستخدم ما يتترجمش.
 */
class ReportExportController extends Controller
{
    public function __invoke(Request $request, string $type, int $id): JsonResponse|BinaryFileResponse
    {
        $weekly = $type === 'weekly_report';
        $format = $request->query('format') === 'pdf' ? 'pdf' : 'docx';

        // نفس بيانات صفحة التقرير في الإدارة (404 لو ما وصلش الإدارة)
        $show = $weekly ? ShowWeeklyReportController::class : ShowMonthlyReportController::class;
        $r = Label::deep(app($show)($request, $id)->getData(true));
        $stage = __('report.stage.'.$r['stage']);

        $dir = storage_path('app/exports');
        File::ensureDirectoryExists($dir);
        $path = $dir.'/'.uniqid('rep_', true).'.'.$format;

        if ($format === 'pdf') {
            try {
                $this->pdf($weekly ? 'exports.weekly' : 'exports.monthly', $r, $stage, $path);
            } catch (Throwable $e) {
                Log::error('report pdf export failed', ['id' => $id, 'error' => $e->getMessage()]);
                File::delete($path);

                return response()->json(['message' => __('hseq.pdf_failed'), 'code' => 'pdf_failed'], 422);
            }
        } else {
            $weekly ? $this->docx($r, $stage, $path) : $this->monthlyDocx($r, $stage, $path);
            DocxRtl::apply($path);
        }

        DB::table('audit_logs')->insert([
            'user_id'      => $request->user()->id,
            'description'  => "تصدير التقرير {$r['reference_no']} بصيغة ".strtoupper($format === 'pdf' ? 'PDF' : 'Word'),
            'is_automatic' => false,
            'at'           => now(),
        ]);

        $mime = $format === 'pdf'
            ? 'application/pdf'
            : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

        return response()->download($path, $r['reference_no'].'.'.$format, ['Content-Type' => $mime])->deleteFileAfterSend();
    }

    // ---------------------------------------------------------------
    // PDF: نفس القالب بـ mPDF (يشبّك الحروف العربية صح)
    // ---------------------------------------------------------------

    private function pdf(string $view, array $r, string $stage, string $path): void
    {
        $tmp = storage_path('app/mpdf');
        File::ensureDirectoryExists($tmp);

        $mpdf = new Mpdf([
            'mode'             => 'utf-8',
            'format'           => 'A4',
            'margin_left'      => 14,
            'margin_right'     => 14,
            'margin_top'       => 14,
            'margin_bottom'    => 14,
            'tempDir'          => $tmp,
            'autoScriptToLang' => true,   // يلقى النص العربي وحده
            'autoLangToFont'   => true,   // ويختارله خط يدعم العربي
        ]);
        $mpdf->SetTitle($r['reference_no']);
        if (app()->getLocale() === 'ar') {
            $mpdf->SetDirectionality('rtl');   // العربي من اليمين لليسار
        }
        $mpdf->WriteHTML(view($view, ['r' => $r, 'stage' => $stage])->render());
        $mpdf->Output($path, Destination::FILE);
    }

    // ---------------------------------------------------------------
    // Word: ملف .docx بـ PhpWord، بنفس الأقسام والجداول
    // ---------------------------------------------------------------

    private function docx(array $r, string $stage, string $path): void
    {
        Settings::setOutputEscapingEnabled(true);   // يحوّل & و < في النصوص باش الملف ما يخربش

        $word = new PhpWord;
        $word->setDefaultFontName('Arial');
        $word->setDefaultFontSize(10);
        $word->addTableStyle('grid', ['borderSize' => 6, 'borderColor' => 'BBBBBB', 'cellMargin' => 60]);
        $word->addTableStyle('plain', ['borderSize' => 0, 'borderColor' => 'FFFFFF', 'cellMargin' => 40]);

        $h1 = ['bold' => true, 'size' => 16];
        $h2 = ['bold' => true, 'size' => 11.5, 'color' => '7A5A1F'];
        $h3 = ['bold' => true, 'size' => 10, 'color' => '444444'];
        $th = ['bgColor' => 'E7E6E6'];
        $auto = ['bgColor' => 'F1F1F1'];
        $fmt = fn ($d) => $d ? implode('/', array_reverse(explode('-', substr((string) $d, 0, 10)))) : '—';

        $sec = $word->addSection(['marginTop' => 800, 'marginBottom' => 800, 'marginLeft' => 800, 'marginRight' => 800]);

        // الرأس
        $sec->addText(__('report.w_title'), $h1);
        $head = $sec->addTable('plain');
        foreach ([
            [__('report.report_no'), $r['reference_no'], __('report.field'), "{$r['site']} ({$r['site_code']})"],
            [__('report.week'), (string) $r['week_no'], __('report.period'), $fmt($r['period_from']).' – '.$fmt($r['period_to'])],
            [__('report.prepared_by'), $r['created_by'] ?? '—', __('report.status'), $stage],
        ] as [$k1, $v1, $k2, $v2]) {
            $head->addRow();
            $c = $head->addCell(4800)->addTextRun();
            $c->addText($k1.': ', ['bold' => true]);
            $c->addText($v1);
            $c = $head->addCell(4800)->addTextRun();
            $c->addText($k2.': ', ['bold' => true]);
            $c->addText($v2);
        }
        $sec->addTextBreak();

        // جدول «اسم : قيمة»
        $pairs = function ($container, array $items, ?array $cellStyle = null) {
            $t = $container->addTable('grid');
            foreach ($items as $x) {
                $t->addRow();
                $t->addCell(3200, $cellStyle)->addText($x['label']);
                $t->addCell(900, $cellStyle)->addText((string) ($x['value'] ?? '—'), [], ['alignment' => 'center']);
            }
        };

        // 1. الإحصائيات (آلي)
        $sec->addText('1. '.__('report.w1').' '.__('report.automatic'), $h2);
        $cols = $sec->addTable('plain');
        $cols->addRow();
        foreach ([__('report.incidents') => 'incidents', __('report.accidents') => 'accidents', __('report.observations_t') => 'observations'] as $title => $key) {
            $cell = $cols->addCell(3300);
            $cell->addText($title, $h3);
            $pairs($cell, $r['auto']['statistics'][$key], $auto);
        }
        $sec->addTextBreak();

        $manual = collect($r['schema']['sections'])->keyBy('no');
        foreach ([2, 3, 4, 5, 6, 7] as $no) {
            if ($no === 3) {
                $sec->addText('3. '.__('report.w3').' '.__('report.automatic'), $h2);
                $pairs($sec, $r['auto']['environment'], $auto);
                $sec->addTextBreak();
                continue;
            }
            if (! $manual->has($no)) {
                continue;
            }
            $m = $manual[$no];
            $data = $r['manual'][$m['key']] ?? [];
            $sec->addText("{$no}. {$m['title']}", $h2);

            foreach ($m['tables'] as $tb) {
                $rows = $data[$tb['key']] ?? [];
                if ($tb['title']) {
                    $sec->addText($tb['title'], $h3);
                }
                $t = $sec->addTable('grid');
                $t->addRow();
                $t->addCell(4000, $th);
                foreach ($tb['cols'] as $c) {
                    $t->addCell(1500, $th)->addText($c['label'], ['bold' => true], ['alignment' => 'center']);
                }
                if ($tb['row_total']) {
                    $t->addCell(1200, $th)->addText(__('report.total'), ['bold' => true], ['alignment' => 'center']);
                }
                foreach ($tb['rows'] as $row) {
                    $v = $rows[$row['key']] ?? [];
                    $t->addRow();
                    $t->addCell(4000)->addText($row['label']);
                    $sum = 0;
                    foreach ($tb['cols'] as $c) {
                        $val = $v[$c['key']] ?? 0;
                        $sum += (float) $val;
                        $t->addCell(1500)->addText((string) $val, [], ['alignment' => 'center']);
                    }
                    if ($tb['row_total']) {
                        $t->addCell(1200)->addText((string) $sum, ['bold' => true], ['alignment' => 'center']);
                    }
                }
                if ($tb['col_total']) {
                    $t->addRow();
                    $t->addCell(4000)->addText(__('report.total'), ['bold' => true]);
                    foreach ($tb['cols'] as $c) {
                        $total = collect($tb['rows'])->sum(fn ($row) => (float) ($rows[$row['key']][$c['key']] ?? 0));
                        $t->addCell(1500)->addText((string) $total, ['bold' => true], ['alignment' => 'center']);
                    }
                }
            }
            $sec->addTextBreak();
        }

        // 8. المعدات خارج الخدمة
        $sec->addText('8. '.__('report.w8'), $h2);
        if (count($r['equipment']) === 0) {
            $sec->addText('—');
        } else {
            $t = $sec->addTable('grid');
            $t->addRow();
            foreach ([__('report.description') => 4000, __('report.date') => 1600, __('report.remarks') => 4000] as $h => $w) {
                $t->addCell($w, $th)->addText($h, ['bold' => true]);
            }
            foreach ($r['equipment'] as $e) {
                $t->addRow();
                $t->addCell(4000)->addText((string) $e['description']);
                $t->addCell(1600)->addText($fmt($e['out_of_service_date']));
                $t->addCell(4000)->addText((string) $e['remarks']);
            }
        }
        $sec->addTextBreak();

        // 9. الأنشطة
        $sec->addText('9. '.__('report.w9'), $h2);
        foreach ($r['schema']['activity_parts'] as $p) {
            $sec->addText($p['label'], $h3);
            foreach (preg_split('/\R/u', (string) ($r['activities'][$p['key']] ?: '—')) as $line) {
                $sec->addText($line);
            }
        }
        $sec->addTextBreak();

        // 10. ملخص الحوادث (آلي)
        $sec->addText('10. '.__('report.w10').' '.__('report.automatic'), $h2);
        if (count($r['auto']['incidents_brief']) === 0) {
            $sec->addText('—');
        } else {
            $t = $sec->addTable('grid');
            $t->addRow();
            foreach ([__('report.no') => 1500, __('report.type') => 800, __('report.date') => 1600, __('report.title') => 2500, __('report.description') => 3500] as $h => $w) {
                $t->addCell($w, $th)->addText($h, ['bold' => true]);
            }
            foreach ($r['auto']['incidents_brief'] as $b) {
                $t->addRow();
                $t->addCell(1500, $auto)->addText((string) $b['reference_no']);
                $t->addCell(800, $auto)->addText((string) $b['type']);
                $t->addCell(1600, $auto)->addText(trim($fmt($b['date']).' '.($b['time'] ?? '')));
                $t->addCell(2500, $auto)->addText((string) $b['title']);
                $t->addCell(3500, $auto)->addText((string) $b['description']);
            }
        }

        $sec->addTextBreak();
        $sec->addText(__('report.exported', ['at' => now('Africa/Tripoli')->format('d/m/Y H:i')]), ['size' => 8.5, 'color' => '777777']);

        IOFactory::createWriter($word, 'Word2007')->save($path);
    }

    // ---------------------------------------------------------------
    // Word للشهري: البنود بقيمها ومصدرها، والأنشطة والمشاكل والحوادث
    // ---------------------------------------------------------------

    private function monthlyDocx(array $r, string $stage, string $path): void
    {
        Settings::setOutputEscapingEnabled(true);

        $word = new PhpWord;
        $word->setDefaultFontName('Arial');
        $word->setDefaultFontSize(10);
        $word->addTableStyle('grid', ['borderSize' => 6, 'borderColor' => 'BBBBBB', 'cellMargin' => 60]);
        $word->addTableStyle('plain', ['borderSize' => 0, 'borderColor' => 'FFFFFF', 'cellMargin' => 40]);

        $h2 = ['bold' => true, 'size' => 11.5, 'color' => '7A5A1F'];
        $th = ['bgColor' => 'E7E6E6'];
        $grp = ['bgColor' => 'F6EFE2', 'gridSpan' => 3];
        $auto = ['bgColor' => 'F1F1F1'];
        $center = ['alignment' => 'center'];
        $sources = __('report.src');
        $fmt = fn ($d) => $d ? implode('/', array_reverse(explode('-', substr((string) $d, 0, 10)))) : '—';
        $num = fn ($v) => $v === null ? '—' : (is_numeric($v) ? rtrim(rtrim(number_format((float) $v, 2, '.', ','), '0'), '.') : (string) $v);
        $lines = function ($sec, ?string $text) {
            foreach (preg_split('/\R/u', (string) ($text ?: '—')) as $line) {
                $sec->addText($line);
            }
        };

        $sec = $word->addSection(['marginTop' => 800, 'marginBottom' => 800, 'marginLeft' => 800, 'marginRight' => 800]);
        $sec->addText(__('report.m_title'), ['bold' => true, 'size' => 16]);

        $head = $sec->addTable('plain');
        foreach ([
            [__('report.report_no'), (string) $r['reference_no'], __('report.field'), "{$r['site']} ({$r['site_code']})"],
            [__('report.month'), (string) $r['month'], __('report.due_date'), $fmt($r['due_date'])],
            [__('report.prepared_by'), $r['created_by'] ?? '—', __('report.status'), $stage],
        ] as [$k1, $v1, $k2, $v2]) {
            $head->addRow();
            $c = $head->addCell(4800)->addTextRun();
            $c->addText($k1.': ', ['bold' => true]);
            $c->addText($v1);
            $c = $head->addCell(4800)->addTextRun();
            $c->addText($k2.': ', ['bold' => true]);
            $c->addText($v2);
        }
        $sec->addTextBreak();

        $sec->addText('1. '.__('report.f1'), $h2);
        $lines($sec, $r['activities_summary']);
        $sec->addTextBreak();
        $sec->addText('2. '.__('report.f2'), $h2);
        $lines($sec, $r['pending_issues']);
        $sec->addTextBreak();

        $sec->addText('3. '.__('report.f3'), $h2);
        $t = $sec->addTable('grid');
        $t->addRow();
        $t->addCell(5800, $th)->addText(__('report.item'), ['bold' => true]);
        $t->addCell(1800, $th)->addText(__('report.value'), ['bold' => true], $center);
        $t->addCell(1800, $th)->addText(__('report.source'), ['bold' => true], $center);
        foreach ($r['schema'] as $group) {
            $t->addRow();
            $t->addCell(9400, $grp)->addText($group['title'], ['bold' => true, 'color' => '7A5A1F']);
            foreach ($group['rows'] as $row) {
                $style = $row['source'] !== 'M' ? $auto : null;
                $t->addRow();
                $t->addCell(5800)->addText($row['label']);
                $t->addCell(1800, $style)->addText($num($r['values'][$group['key'].'.'.$row['key']] ?? null), [], $center);
                $t->addCell(1800)->addText($sources[$row['source']] ?? $row['source'], ['color' => '666666', 'size' => 8.5], $center);
            }
        }
        $sec->addTextBreak();

        $reasons = (array) $r['flag_reasons'];
        if (count($reasons) > 0) {
            $sec->addText(__('report.flag_notes'), $h2);
            $t = $sec->addTable('grid');
            foreach ($reasons as $key => $reason) {
                $t->addRow();
                $t->addCell(3500)->addText((string) $key);
                $t->addCell(5900)->addText((string) $reason);
            }
            $sec->addTextBreak();
        }

        $sec->addText('4. '.__('report.f4'), $h2);
        if (count($r['brief']) === 0) {
            $sec->addText('—');
        } else {
            $t = $sec->addTable('grid');
            $t->addRow();
            foreach ([__('report.no') => 1500, __('report.type') => 800, __('report.date') => 1600, __('report.title') => 2500, __('report.description') => 3500] as $h => $w) {
                $t->addCell($w, $th)->addText($h, ['bold' => true]);
            }
            foreach ($r['brief'] as $b) {
                $t->addRow();
                $t->addCell(1500)->addText((string) $b['reference_no']);
                $t->addCell(800)->addText((string) $b['type']);
                $t->addCell(1600)->addText(trim($fmt($b['date']).' '.($b['time'] ?? '')));
                $t->addCell(2500)->addText((string) $b['title']);
                $t->addCell(3500)->addText((string) $b['description']);
            }
        }

        $sec->addTextBreak();
        $sec->addText(__('report.sources_note'), ['size' => 8.5, 'color' => '777777']);
        $sec->addText(__('report.exported', ['at' => now('Africa/Tripoli')->format('d/m/Y H:i')]), ['size' => 8.5, 'color' => '777777']);

        IOFactory::createWriter($word, 'Word2007')->save($path);
    }
}