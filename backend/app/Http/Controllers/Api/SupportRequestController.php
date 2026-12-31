<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\SupportRequestMail;
use App\Models\User;
use App\Services\CaseNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * «هل تواجه مشكلة؟» — طلب مساعدة من صفحة الدخول (بدون تسجيل دخول).
 * POST /support-requests   { employee_no, category, message }   (حد: 3 طلبات في الساعة)
 *
 * - ما يطلبش كلمة المرور أبدًا.
 * - نفس الرد سواء الرقم الوظيفي موجود ولا لا، باش ما نكشفوش الأرقام المسجّلة.
 * - يوصل لكل مدير نظام مفعّل: إشعار في الجرس + بريد.
 * - الرد من مدير النظام يمشي لبريد الموظف المسجّل في النظام، مش لأي بريد يكتبه.
 */
class SupportRequestController extends Controller
{
    public const CATEGORIES = ['inactive', 'email', 'login', 'other'];

    public function store(Request $request, CaseNotifier $notifier): JsonResponse
    {
        $data = $request->validate([
            'employee_no' => ['required', 'string', 'max:20'],
            'category' => ['required', 'in:'.implode(',', self::CATEGORIES)],
            'message' => ['required', 'string', 'min:5', 'max:1000'],
        ]);

        $empNo = trim($data['employee_no']);
        $user = User::where('employee_no', $empNo)->first();

        $id = DB::transaction(function () use ($data, $empNo, $user, $request) {
            $year = now()->year;
            $n = DB::table('support_requests')->where('reference_no', 'like', "SUP-{$year}-%")->lockForUpdate()->count() + 1;

            return DB::table('support_requests')->insertGetId([
                'reference_no' => sprintf('SUP-%d-%04d', $year, $n),
                'employee_no' => $empNo,
                'user_id' => $user?->id,
                'category' => $data['category'],
                'message' => trim($data['message']),
                'status' => 'New',
                'ip' => $request->ip(),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        });
        $ref = DB::table('support_requests')->where('id', $id)->value('reference_no');

        // مديرو النظام: إشعار + بريد (فشل البريد ما يوقفش الطلب)
        $notifier->supportRequest($id, $ref, $empNo);
        foreach (User::where('role', 'SystemAdmin')->where('is_active', true)->whereNotNull('email')->get() as $admin) {
            try {
                Mail::to($admin->email)->send(new SupportRequestMail($ref, $empNo, $user, $data['category'], trim($data['message'])));
            } catch (\Throwable $e) {
                Log::warning('فشل إرسال بريد طلب المساعدة: '.$e->getMessage());
            }
        }

        return response()->json(['reference_no' => $ref, 'message' => __('support.sent', ['ref' => $ref])], 201);
    }
}