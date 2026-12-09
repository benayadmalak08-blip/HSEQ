<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\WritesAuditLog;
use App\Models\Site;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;

class SiteController extends Controller
{
    use WritesAuditLog;

    public function index()
    {
        return response()->json(['sites' => Site::orderBy('code')->get()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'max:10', 'unique:sites,code'],
            'name' => ['required', 'string', 'max:150'],
        ]);
        $site = Site::create($data);
        $this->logAction($request->user()->id, "إضافة حقل {$site->code}");
        return response()->json(['site' => $site], 201);
    }

    public function update(Request $request, Site $site)
    {
        // الرمز لا يُعدَّل (مفتاح ومُشار إليه) — الاسم فقط
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150'],
        ]);
        $site->update($data);
        $this->logAction($request->user()->id, "تعديل حقل {$site->code}");
        return response()->json(['site' => $site]);
    }

    public function destroy(Request $request, Site $site)
    {
        try {
            $site->delete();
        } catch (QueryException $e) {
            return response()->json(['message' => 'لا يمكن حذف الحقل لأنه مستخدم في تقارير أو حسابات.'], 409);
        }
        $this->logAction($request->user()->id, "حذف حقل {$site->code}");
        return response()->json(['message' => 'تم الحذف.']);
    }
}