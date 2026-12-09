<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\WritesAuditLog;
use App\Models\GoldenRule;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class GoldenRuleController extends Controller
{
    use WritesAuditLog;

    public function index()
    {
        return response()->json(['golden_rules' => GoldenRule::orderBy('name')->get()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150', 'unique:golden_rules,name'],
        ]);
        $rule = GoldenRule::create($data);
        $this->logAction($request->user()->id, "إضافة قاعدة ذهبية: {$rule->name}");
        return response()->json(['golden_rule' => $rule], 201);
    }

    public function update(Request $request, GoldenRule $goldenRule)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:150',
                       Rule::unique('golden_rules', 'name')->ignore($goldenRule->id)],
        ]);
        $goldenRule->update($data);
        $this->logAction($request->user()->id, "تعديل قاعدة ذهبية: {$goldenRule->name}");
        return response()->json(['golden_rule' => $goldenRule]);
    }

    public function destroy(Request $request, GoldenRule $goldenRule)
    {
        try {
            $goldenRule->delete();
        } catch (QueryException $e) {
            return response()->json(['message' => 'لا يمكن حذف القاعدة لأنها مستخدمة.'], 409);
        }
        $this->logAction($request->user()->id, "حذف قاعدة ذهبية: {$goldenRule->name}");
        return response()->json(['message' => 'تم الحذف.']);
    }
}