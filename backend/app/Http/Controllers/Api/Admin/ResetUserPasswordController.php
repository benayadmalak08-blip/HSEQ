<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\ManagesUsers;
use App\Mail\PasswordResetMail;
use App\Models\PasswordResetRequest;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class ResetUserPasswordController extends Controller
{
    use ManagesUsers;

    // FR-114ج: إعادة تعيين كلمة المرور (عشوائية + إيميل)
    public function __invoke(Request $request, User $user)
    {
        $temp = Str::password(10, true, true, false, false);
        $user->update(['password' => $temp, 'must_change_password' => true]);

        $this->sendMail($user->email, new PasswordResetMail($user, $temp));
        $this->logAction($request->user()->id, "إعادة تعيين كلمة مرور حساب {$user->employee_no}");

        // علّم أي طلب نسيان معلّق لهذا الموظف أنه تمّت معالجته
        PasswordResetRequest::where('employee_no', $user->employee_no)
            ->where('status', 'pending')
            ->update([
                'status'      => 'resolved',
                'resolved_by' => $request->user()->id,
                'resolved_at' => now(),
            ]);

        return response()->json(['message' => 'تم إرسال كلمة مرور جديدة إلى بريد الموظف.']);
    }
}