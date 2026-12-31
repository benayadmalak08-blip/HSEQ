<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * UC-24 / FR-99: إضافة تقرير سابق بصيغة PDF إلى الأرشيف كما هو (أخصائي التقارير – الإدارة).
 * POST /hq/legacy-reports  (file, site, type = Weekly|Monthly, period)
 *
 * - يُرفض أي ملف غير PDF (3أ)، والبيانات الناقصة يطلبها (3ب).
 * - يتحفظ في storage/app/public/legacy ويطلع في أرشيف التقارير للقراءة فقط (لا تعديل ولا حذف).
 */
class LegacyReportController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'file' => ['required', 'file', 'mimes:pdf', 'mimetypes:application/pdf', 'max:10240'],
            'site' => ['required', 'string', 'exists:sites,code'],
            'type' => ['required', 'in:Weekly,Monthly'],
            'period' => ['required', 'string', 'max:100'],
        ], [
            'file.mimes' => __('import.pdf_only'),
            'file.mimetypes' => __('import.pdf_only'),
        ]);

        $path = $request->file('file')->store('legacy', 'public');
        $id = DB::table('legacy_reports')->insertGetId([
            'site_code' => $data['site'],
            'created_by' => $request->user()->id,
            'type' => $data['type'],
            'period_text' => trim($data['period']),
            'pdf_path' => $path,
        ]);

        DB::table('audit_logs')->insert([
            'user_id' => $request->user()->id,
            'description' => "إضافة تقرير سابق PDF ({$data['type']}، {$data['site']}، ".trim($data['period']).') إلى الأرشيف',
            'is_automatic' => false,
            'at' => now(),
        ]);

        return response()->json(['id' => $id, 'message' => __('import.legacy_done')], 201);
    }
}