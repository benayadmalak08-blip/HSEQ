<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\WritesAuditLog;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

// إيقاف عنصر في قائمة ثابتة أو إعادة تفعيله (بدل الحذف)
// العنصر الموقوف ما يظهرش في نماذج الإدخال الجديدة، ويبقى في البلاغات القديمة
class ToggleLookupController extends Controller
{
    use WritesAuditLog;

    // اسم القائمة في الرابط => [الجدول، المفتاح، اسم العنصر في السجل]
    private const LISTS = [
        'sites'        => ['sites', 'code', 'حقل'],
        'departments'  => ['departments', 'id', 'قسم'],
        'golden-rules' => ['golden_rules', 'id', 'قاعدة ذهبية'],
        'case-types'   => ['case_types', 'code', 'نوع بلاغ'],
    ];

    public function __invoke(Request $request, string $list, string $key)
    {
        [$table, $col, $label] = self::LISTS[$list];

        $item = DB::table($table)->where($col, $key)->first();
        abort_if(! $item, 404);

        $activate = ! $item->is_active;

        if (! $activate) {
            // لازم يبقى عنصر واحد مفعّل على الأقل في كل قائمة، باش نماذج الإدخال ما تقعدش فاضية
            $activeCount = DB::table($table)->where('is_active', true)->count();
            if ($activeCount <= 1) {
                return response()->json(['message' => 'لا يمكن إيقاف آخر عنصر مفعّل في القائمة.'], 409);
            }

            // الحقل اللي فيه حسابات مفعّلة ما يتوقفش، لأن أصحابها مربوطين بيه
            if ($table === 'sites' && DB::table('users')->where('site_code', $key)->where('is_active', true)->exists()) {
                return response()->json(['message' => 'لا يمكن إيقاف حقل فيه حسابات مفعّلة. انقل الحسابات أو عطّلها أولًا.'], 409);
            }
        }

        DB::table($table)->where($col, $key)->update(['is_active' => $activate, 'updated_at' => now()]);

        $name = $col === 'code' ? "{$item->code} ({$item->name})" : $item->name;
        $this->logAction($request->user()->id, ($activate ? 'تفعيل ' : 'إيقاف ') . "{$label}: {$name}");

        return response()->json(['is_active' => $activate]);
    }
}