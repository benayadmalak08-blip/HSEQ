<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Log;
use App\Support\DocxRtl;
use App\Support\Label;
use Mpdf\Mpdf;
use Mpdf\Output\Destination;
use PhpOffice\PhpWord\IOFactory;
use PhpOffice\PhpWord\PhpWord;
use PhpOffice\PhpWord\Settings;
use PhpOffice\PhpWord\Shared\Html;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Throwable;

/**
 * تصدير التقرير الأسبوعي المجمّع (MOG-HSEQ-Weekly) Word / PDF — نفس أقسام نموذج الشركة 1–14.
 * GET /hq/consolidated-weekly/{id}/export?format=docx|pdf
 *
 * - البيانات نفسها اللي في الصفحة (بعد الاعتماد: الأرقام المثبّتة).
 * - Word و PDF من نفس القالب: resources/views/exports/consolidated_weekly_body.blade.php
 * - لو تعذّر PDF ← 422 pdf_failed (تقترح Word)، ويُكتب التصدير في سجل التدقيق.
 */
class ConsolidatedWeeklyExportController extends Controller
{
   

    public function __invoke(Request $request, int $id): JsonResponse|BinaryFileResponse
    {
        $format = $request->query('format') === 'pdf' ? 'pdf' : 'docx';
                $r = Label::deep(app(ConsolidatedWeeklyController::class)->show($request, $id)->getData(true));
        $stage = __('report.stage.'.$r['stage']);

        $dir = storage_path('app/exports');
        File::ensureDirectoryExists($dir);
        $path = $dir.'/'.uniqid('cw_', true).'.'.$format;

        try {
            $format === 'pdf' ? $this->pdf($r, $stage, $path) : $this->docx($r, $stage, $path);
        } catch (Throwable $e) {
            Log::error('consolidated weekly export failed', ['id' => $id, 'format' => $format, 'error' => $e->getMessage()]);
            File::delete($path);

            return response()->json([
                'message' => $format === 'pdf' ? __('hseq.pdf_failed') : __('hseq.export_failed'),
                'code'    => $format === 'pdf' ? 'pdf_failed' : 'export_failed',
            ], 422);
        }

        DB::table('audit_logs')->insert([
            'user_id'      => $request->user()->id,
            'description'  => "تصدير التقرير {$r['reference_no']} بصيغة ".($format === 'pdf' ? 'PDF' : 'Word'),
            'is_automatic' => false,
            'at'           => now(),
        ]);

        $mime = $format === 'pdf'
            ? 'application/pdf'
            : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

        return response()->download($path, $r['reference_no'].'.'.$format, ['Content-Type' => $mime])->deleteFileAfterSend();
    }

    private function pdf(array $r, string $stage, string $path): void
    {
        $tmp = storage_path('app/mpdf');
        File::ensureDirectoryExists($tmp);

        $mpdf = new Mpdf([
            'mode' => 'utf-8', 'format' => 'A4',
            'margin_left' => 12, 'margin_right' => 12, 'margin_top' => 12, 'margin_bottom' => 12,
            'tempDir' => $tmp, 'autoScriptToLang' => true, 'autoLangToFont' => true,
        ]);
        $mpdf->SetTitle($r['reference_no']);
                if (app()->getLocale() === 'ar') {
            $mpdf->SetDirectionality('rtl');   // العربي من اليمين لليسار
        }
        $mpdf->WriteHTML(view('exports.consolidated_weekly', ['r' => $r, 'stage' => $stage])->render());
        $mpdf->Output($path, Destination::FILE);
    }

    private function docx(array $r, string $stage, string $path): void
    {
        Settings::setOutputEscapingEnabled(true);

        $word = new PhpWord;
        $word->setDefaultFontName('Arial');
        $word->setDefaultFontSize(9.5);
        $word->addTitleStyle(1, ['bold' => true, 'size' => 16]);
        $word->addTitleStyle(2, ['bold' => true, 'size' => 11.5, 'color' => '7A5A1F'], ['spaceBefore' => 200, 'spaceAfter' => 80]);
        $word->addTitleStyle(3, ['bold' => true, 'size' => 9.5, 'color' => '444444'], ['spaceBefore' => 80, 'spaceAfter' => 40]);

        $sec = $word->addSection(['marginTop' => 700, 'marginBottom' => 700, 'marginLeft' => 700, 'marginRight' => 700]);

        // نفس جسم الـ PDF، وكل جدول بإطار رمادي
        $html = view('exports.consolidated_weekly_body', ['r' => $r, 'stage' => $stage])->render();
        $html = preg_replace('/\{\{--.*?--\}\}/s', '', $html);
        $html = str_replace('<table>', '<table style="width:100%; border:1px solid #BBBBBB;">', $html);
        $html = str_replace(['<th>', '<td>'], ['<th style="border:1px solid #BBBBBB; background-color:#E7E6E6;">', '<td style="border:1px solid #BBBBBB;">'], $html);
        Html::addHtml($sec, $html, false, false);

        IOFactory::createWriter($word, 'Word2007')->save($path);
                DocxRtl::apply($path);
    }
}