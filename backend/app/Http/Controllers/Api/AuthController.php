<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    // تسجيل الدخول: FR-01 → FR-04، FR-08، FR-09، NFR-SEC-06
    public function login(Request $request)
    {
        $data = $request->validate([
            'employee_no' => ['required', 'string'],
            'password'    => ['required', 'string'],
            'device'      => ['nullable', 'string', 'max:50'],   // web أو اسم الهاتف
        ]);

        $user = User::where('employee_no', $data['employee_no'])->first();

        // 1) الحساب موقوف مؤقتًا
        if ($user && $user->locked_until && $user->locked_until->isFuture()) {
            $minutes = (int) ceil(now()->diffInMinutes($user->locked_until));
            return response()->json([
                'message' => "تم إيقاف الدخول مؤقتًا بسبب محاولات خاطئة متكررة. حاول بعد {$minutes} دقيقة.",
            ], 423);
        }

        // 2) رقم وظيفي أو كلمة مرور خاطئة (رسالة واحدة لا تحدد أيهما – FR-02)
        if (! $user || ! Hash::check($data['password'], $user->password)) {
            if ($user) {
                $user->failed_attempts++;
                if ($user->failed_attempts >= 5) {
                    $user->locked_until = now()->addMinutes(15);
                    $user->failed_attempts = 0;
                    $this->log($user->id, 'إيقاف الدخول 15 دقيقة بعد 5 محاولات خاطئة');
                }
                $user->save();
            }
            return response()->json(['message' => 'الرقم الوظيفي أو كلمة المرور غير صحيحة.'], 401);
        }

        // 3) الحساب معطّل (FR-03)
        if (! $user->is_active) {
            return response()->json(['message' => 'هذا الحساب معطّل. تواصل مع مدير النظام.'], 403);
        }

        // 4) دخول ناجح
        $user->update([
            'failed_attempts' => 0,
            'locked_until'    => null,
            'last_login_at'   => now(),
        ]);
        $token = $user->createToken($data['device'] ?? 'web')->plainTextToken;
        $this->log($user->id, 'تسجيل دخول');

        return response()->json([
            'token'                => $token,
            'must_change_password' => $user->must_change_password,   // FR-05
            'user'                 => $this->userData($user),
        ]);
    }

    // تغيير كلمة المرور: FR-05 → FR-08
    public function changePassword(Request $request)
    {
        $data = $request->validate([
            'current_password' => ['required', 'string'],
            'new_password'     => ['required', 'string', 'min:8', 'regex:/[A-Za-z]/', 'regex:/[0-9]/', 'confirmed'],
        ]);

        $user = $request->user();

        if (! Hash::check($data['current_password'], $user->password)) {
            return response()->json(['message' => 'كلمة المرور الحالية غير صحيحة.'], 422);
        }

        $user->update([
            'password'             => $data['new_password'],   // تتشفّر آليًا (hashed)
            'must_change_password' => false,
        ]);
        $this->log($user->id, 'تغيير كلمة المرور');

        return response()->json(['message' => 'تم تغيير كلمة المرور.']);
    }

    // تسجيل الخروج: FR-10
    public function logout(Request $request)
    {
        $user = $request->user();
        $user->currentAccessToken()->delete();   // إلغاء رمز الجلسة
        $user->update(['fcm_token' => null]);    // إيقاف إشعارات الهاتف

        return response()->json(['message' => 'تم تسجيل الخروج.']);
    }

    // بيانات المستخدم: FR-11
    public function me(Request $request)
    {
        return response()->json(['user' => $this->userData($request->user())]);
    }

    private function userData(User $user): array
    {
        return [
            'id'          => $user->id,
            'employee_no' => $user->employee_no,
            'name'        => $user->name,
            'email'       => $user->email,
            'role'        => $user->role,
            'site_code'   => $user->site_code,   // فارغ = الإدارة الرئيسية
        ];
    }

    private function log(?int $userId, string $description): void
    {
        DB::table('audit_logs')->insert([
            'user_id'      => $userId,
            'description'  => $description,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }
}