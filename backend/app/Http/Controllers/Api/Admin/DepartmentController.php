<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\WritesAuditLog;
use App\Models\Department;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class DepartmentController extends Controller
{
    use WritesAuditLog;

    public function index()
    {
        return response()->json(['departments' => Department::orderBy('name')->get()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150', 'unique:departments,name'],
        ]);
        $dept = Department::create($data);
        $this->logAction($request->user()->id, "إضافة قسم: {$dept->name}");
        return response()->json(['department' => $dept], 201);
    }

    public function update(Request $request, Department $department)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150',
                       Rule::unique('departments', 'name')->ignore($department->id)],
        ]);
        $department->update($data);
        $this->logAction($request->user()->id, "تعديل قسم: {$department->name}");
        return response()->json(['department' => $department]);
    }

    public function destroy(Request $request, Department $department)
    {
        try {
            $department->delete();
        } catch (QueryException $e) {
            return response()->json(['message' => 'لا يمكن حذف القسم لأنه مستخدم في إجراءات أو حالات.'], 409);
        }
        $this->logAction($request->user()->id, "حذف قسم: {$department->name}");
        return response()->json(['message' => 'تم الحذف.']);
    }
}