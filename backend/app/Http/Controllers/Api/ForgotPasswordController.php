<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\ResetCodeMail;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;

// «نسيت كلمة المرور»: النظام يبعت رمزًا لبريد الموظف، والموظف يختار كلمة مرور جديدة بنفسه
class ForgotPasswordController extends Controller
{
    private const CODE_MINUTES = 15;   // مدة صلاحية الرمز

    // الخطوة 1: إرسال رمز من 6 أرقام إلى البريد
    public function sendCode(Request $request)
    {
        $data = $request->validate(['employee_no' => ['required', 'string']]);

        $user = User::where('employee_no', $data['employee_no'])->where('is_active', true)->first();

        if ($user) {
            $code = (string) random_int(100000, 999999);

            // جدول Laravel الجاهز password_reset_tokens: رمز واحد لكل بريد، محفوظ مشفّرًا
            DB::table('password_reset_tokens')->updateOrInsert(
                ['email' => $user->email],
                ['token' => Hash::make($code), 'created_at' => now()]
            );

            try {
                Mail::to($user->email)->send(new ResetCodeMail($user, $code, self::CODE_MINUTES));
            } catch (\Throwable $e) {
                \Log::warning('فشل إرسال رمز الاستعادة: ' . $e->getMessage());
            }
        }

        // رد موحّد دائمًا: ما نكشفوش هل الرقم الوظيفي موجود ولا لا
        return response()->json([
            'message' => 'إذا كان الرقم الوظيفي صحيحًا، وصلك رمز على بريدك الإلكتروني.',
        ]);
    }

    // الخطوة 2: التحقق من الرمز وتعيين كلمة المرور الجديدة
    public function reset(Request $request)
    {
        $data = $request->validate([
            'employee_no' => ['required', 'string'],
            'code'        => ['required', 'digits:6'],
            'password'    => ['required', 'string', 'min:8', 'regex:/[A-Za-z]/', 'regex:/[0-9]/', 'confirmed'],
        ]);

        $fail = fn () => response()->json(['message' => 'الرمز غير صحيح أو منتهي الصلاحية.'], 422);

        $user = User::where('employee_no', $data['employee_no'])->where('is_active', true)->first();
        if (! $user) return $fail();

        $row = DB::table('password_reset_tokens')->where('email', $user->email)->first();
        if (! $row
            || now()->diffInMinutes($row->created_at, true) > self::CODE_MINUTES
            || ! Hash::check($data['code'], $row->token)) {
            return $fail();
        }

        $user->update([
            'password'             => $data['password'],   // تتشفّر آليًا (hashed)
            'must_change_password' => false,
            'failed_attempts'      => 0,
            'locked_until'         => null,
        ]);
        $user->tokens()->delete();   // إنهاء أي جلسة قديمة
        DB::table('password_reset_tokens')->where('email', $user->email)->delete();

        DB::table('audit_logs')->insert([
            'user_id' => $user->id, 'description' => 'استعادة كلمة المرور عبر رمز البريد',
            'is_automatic' => false, 'at' => now(),
        ]);

        return response()->json(['message' => 'تم تعيين كلمة المرور الجديدة. يمكنك الدخول الآن.']);
    }
}