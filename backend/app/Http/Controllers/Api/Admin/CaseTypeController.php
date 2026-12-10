<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\WritesAuditLog;
use App\Models\CaseType;
use Illuminate\Http\Request;

// أنواع البلاغات (UA, UC, NM, INC): إضافة وتعديل فقط حسب الـ SRS
class CaseTypeController extends Controller
{
    use WritesAuditLog;

    public function index()
    {
        return response()->json(['case_types' => CaseType::orderBy('code')->get()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'max:5', 'alpha', 'unique:case_types,code'],
            'name' => ['required', 'string', 'max:150', 'unique:case_types,name'],
        ]);
        $data['code'] = strtoupper($data['code']);
        $type = CaseType::create($data);
        $this->logAction($request->user()->id, "إضافة نوع بلاغ {$type->code}");
        return response()->json(['case_type' => $type], 201);
    }

    public function update(Request $request, CaseType $caseType)
    {
        // الرمز لا يُعدَّل لأن البلاغات مربوطة بيه — الاسم فقط
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150', 'unique:case_types,name,' . $caseType->code . ',code'],
        ]);
        $caseType->update($data);
        $this->logAction($request->user()->id, "تعديل نوع بلاغ {$caseType->code}");
        return response()->json(['case_type' => $caseType]);
    }
}