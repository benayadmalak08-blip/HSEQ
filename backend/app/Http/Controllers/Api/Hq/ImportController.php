<?php

namespace App\Http\Controllers\Api\Hq;

use App\Http\Controllers\Controller;
use App\Support\CaseImport;
use App\Support\Xlsx;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Str;
use RuntimeException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * UC-23 / FR-94 إلى FR-98: استيراد سجلات البلاغات السابقة من Excel (أخصائي التقارير – الإدارة).
 *
 * 0) GET  /hq/import/sites                      ← الحقول
 * 1) POST /hq/import/check   (file, site)        ← يفحص الصفوف ويرجّع السليمة والتي تحتاج تصحيح
 * 2) POST /hq/import/run     (token, accept)     ← ينشئ البلاغات (ممنوع لو فيه صف يحتاج تصحيح يدوي، FR-96)
 * 3) GET  /hq/import/{token}/errors              ← ملف Excel بالصفوف اللي تحتاج تصحيح وسبب كل واحد (3ب)
 *
 * الملف يتحفظ مؤقتًا بين الفحص والاستيراد في storage/app/private/imports، ويتمسح بعد الاستيراد.
 * الإلغاء (4أ) = ما يرصش «استيراد»، وما يتضاف حتى بلاغ.
 */
class ImportController extends Controller
{
    /** GET /hq/import/sites — الحقول الفعّالة لاختيار حقل السجل أو التقرير */
    public function sites(): JsonResponse
    {
        return response()->json(DB::table('sites')->where('is_active', true)->orderBy('name')->get(['code', 'name']));
    }

    public function check(Request $request): JsonResponse
    {
        $data = $request->validate([
            'file' => ['required', 'file', 'max:10240'],
            'site' => ['required', 'string', 'exists:sites,code'],
        ]);
        $file = $request->file('file');
        if (strtolower($file->getClientOriginalExtension()) !== 'xlsx') {
            return response()->json(['message' => __('import.not_xlsx'), 'code' => 'not_xlsx'], 422);
        }

        $token = (string) Str::uuid();
        $dir = $this->dir();
        $file->move($dir, "{$token}.xlsx");
        File::put("{$dir}/{$token}.json", json_encode([
            'user' => $request->user()->id,
            'site' => $data['site'],
            'name' => $file->getClientOriginalName(),
        ]));

        $res = $this->checkFile($token, $data['site']);
        if ($res instanceof JsonResponse) {
            $this->forget($token);

            return $res;
        }

        return response()->json(['token' => $token, 'file' => $file->getClientOriginalName(), 'site' => $data['site']] + $this->summary($res));
    }

    public function run(Request $request): JsonResponse
    {
        $data = $request->validate([
            'token' => ['required', 'uuid'],
            'accept' => ['boolean'],
        ]);
        $meta = $this->meta($data['token'], $request);
        if (! $meta) {
            return response()->json(['message' => __('import.expired'), 'code' => 'expired'], 422);
        }

        $res = $this->checkFile($data['token'], $meta['site']);
        if ($res instanceof JsonResponse) {
            return $res;
        }

        $rows = collect($res['rows'])->reject(fn ($r) => $r['duplicate']);
        $errors = $rows->where('status', 'error')->count();
        $fixes = $rows->where('status', 'fix')->count();
        if ($errors > 0) {
            return response()->json(['message' => __('import.has_errors', ['n' => $errors]), 'code' => 'has_errors'], 422);
        }
        if ($fixes > 0 && ! ($data['accept'] ?? false)) {
            return response()->json(['message' => __('import.needs_accept', ['n' => $fixes]), 'code' => 'needs_accept'], 422);
        }
        if ($rows->isEmpty()) {
            return response()->json(['message' => __('import.nothing'), 'code' => 'nothing'], 422);
        }

        $out = (new CaseImport)->import($res, $meta['site'], $request->user()->id, $meta['name']);
        $this->forget($data['token']);

        return response()->json($out + ['message' => __('import.done', ['n' => $out['created']])]);
    }

    public function errors(Request $request, string $token): JsonResponse|BinaryFileResponse
    {
        $meta = Str::isUuid($token) ? $this->meta($token, $request) : null;
        if (! $meta) {
            return response()->json(['message' => __('import.expired'), 'code' => 'expired'], 422);
        }
        $res = $this->checkFile($token, $meta['site']);
        if ($res instanceof JsonResponse) {
            return $res;
        }

        // نفس أعمدة الملف الأصلي + عمود «سبب التصحيح»، باش يصحّحها ويرفعها من جديد
        $width = max(array_keys($res['header']) ?: [0]) + 1;
        $headers = array_map(fn ($i) => (string) ($res['header'][$i] ?? ''), range(0, $width - 1));
        $headers[] = __('import.col_error');
        $rows = [];
        foreach ($res['rows'] as $r) {
            if ($r['status'] !== 'error') {
                continue;
            }
            $line = array_map(fn ($i) => $r['raw'][$i] ?? null, range(0, $width - 1));
            $line[] = implode(' | ', array_column($r['errors'], 'msg'));
            $rows[] = $line;
        }

        $path = Xlsx::write(__('import.errors_sheet'), $headers, $rows, app()->getLocale() === 'ar');
        $name = pathinfo($meta['name'], PATHINFO_FILENAME).' - errors.xlsx';

        return response()->download($path, $name)->deleteFileAfterSend();
    }

    // ---------------------------------------------------------------

    /** يفحص الملف المحفوظ، أو يرجّع رد خطأ جاهز */
    private function checkFile(string $token, string $site): array|JsonResponse
    {
        try {
            $res = (new CaseImport)->check("{$this->dir()}/{$token}.xlsx", $site);
        } catch (RuntimeException $e) {
            $code = $e->getMessage();
            if (str_starts_with($code, 'missing_columns:')) {
                return response()->json(['message' => __('import.missing_columns', ['cols' => substr($code, 16)]), 'code' => 'missing_columns'], 422);
            }
            $code = in_array($code, ['not_xlsx', 'no_header'], true) ? $code : 'not_xlsx';

            return response()->json(['message' => __("import.{$code}"), 'code' => $code], 422);
        }
        if (! $res['rows']) {
            return response()->json(['message' => __('import.empty'), 'code' => 'empty'], 422);
        }

        return $res;
    }

    /** اللي يرجع للواجهة: العدّادات وكل صف بدون القيم الخام */
    private function summary(array $res): array
    {
        $rows = array_map(fn ($r) => [
            'row' => $r['row'],
            'reference_no' => $r['reference_no'],
            'status' => $r['status'],
            'type' => $r['values']['type'],
            'date' => $r['values']['date'],
            'open' => $r['values']['open'],
            'summary' => $r['values']['title'],
            'errors' => $r['errors'],
            'fixes' => $r['fixes'],
        ], $res['rows']);

        $count = fn ($s) => count(array_filter($rows, fn ($r) => $r['status'] === $s));

        return [
            'year' => $res['year'],
            'counts' => ['total' => count($rows), 'ok' => $count('ok'), 'fix' => $count('fix'), 'error' => $count('error'), 'duplicate' => $count('duplicate')],
            'rows' => $rows,
        ];
    }

    private function meta(string $token, Request $request): ?array
    {
        $file = "{$this->dir()}/{$token}.json";
        if (! File::exists($file) || ! File::exists("{$this->dir()}/{$token}.xlsx")) {
            return null;
        }
        $meta = json_decode(File::get($file), true);

        return (int) ($meta['user'] ?? 0) === (int) $request->user()->id ? $meta : null;
    }

    private function forget(string $token): void
    {
        File::delete(["{$this->dir()}/{$token}.xlsx", "{$this->dir()}/{$token}.json"]);
    }

    private function dir(): string
    {
        $dir = storage_path('app/private/imports');
        File::ensureDirectoryExists($dir);

        return $dir;
    }
}