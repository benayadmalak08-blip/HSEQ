<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\PasswordResetRequest;
use App\Models\User;
use Illuminate\Http\Request;

class ForgotPasswordController extends Controller
{
    public function __invoke(Request $request)
    {
        $data = $request->validate([
            'employee_no' => ['required', 'string'],
        ]);

        $user = User::where('employee_no', $data['employee_no'])->first();

        // نسجّل الطلب فقط لو الموظف موجود، وبدون تكرار طلب معلّق
        if ($user) {
            PasswordResetRequest::firstOrCreate([
                'employee_no' => $user->employee_no,
                'status'      => 'pending',
            ]);
        }

        // رد موحّد دائمًا (أمان: ما نكشفش إذا الرقم موجود ولا لا)
        return response()->json([
            'message' => 'إذا كان الرقم الوظيفي صحيحًا، تم إرسال طلبك إلى مدير النظام.',
        ]);
    }
}