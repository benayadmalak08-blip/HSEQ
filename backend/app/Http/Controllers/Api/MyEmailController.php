<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\EmailChangedMail;
use App\Mail\EmailVerifyCodeMail;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * الموظف يغيّر بريده بنفسه من الإعدادات (وهو داخل حسابه):
 * POST /me/email/request  { email, password }  ← يتأكد من كلمة المرور ويبعت رمز للبريد الجديد
 * POST /me/email/confirm  { code }             ← يتأكد من الرمز ويغيّر البريد، وينبّه البريد القديم
 *
 * الرمز 6 أرقام، صالح 15 دقيقة، و5 محاولات بس. محفوظ مشفّرًا في الكاش، مش في قاعدة البيانات.
 */
class MyEmailController extends Controller
{
    private const MINUTES = 15;
    private const MAX_TRIES = 5;

    private function key(int $userId): string
    {
        return "email_change:{$userId}";
    }

    public function request(Request $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->validate([
            'email' => ['required', 'string', 'email:rfc', 'max:150'],
            'password' => ['required', 'string'],
        ]);
        $email = strtolower(trim($data['email']));

        if (! Hash::check($data['password'], $user->password)) {
            return response()->json(['message' => __('hseq.email_wrong_password')], 422);
        }
        if ($email === strtolower((string) $user->email)) {
            return response()->json(['message' => __('hseq.email_same')], 422);
        }
        if (DB::table('users')->whereRaw('LOWER(email) = ?', [$email])->where('id', '!=', $user->id)->exists()) {
            return response()->json(['message' => __('hseq.email_taken')], 422);
        }

        $code = (string) random_int(100000, 999999);
        Cache::put($this->key($user->id), ['email' => $email, 'code' => Hash::make($code), 'tries' => 0], now()->addMinutes(self::MINUTES));

        try {
            Mail::to($email)->send(new EmailVerifyCodeMail($user, $email, $code, self::MINUTES));
        } catch (\Throwable $e) {
            Log::warning('فشل إرسال رمز تأكيد البريد: '.$e->getMessage());
            Cache::forget($this->key($user->id));

            return response()->json(['message' => __('hseq.email_send_failed')], 503);
        }

        return response()->json(['message' => __('hseq.email_code_sent', ['email' => $email]), 'minutes' => self::MINUTES]);
    }

    public function confirm(Request $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->validate(['code' => ['required', 'digits:6']]);
        $key = $this->key($user->id);
        $row = Cache::get($key);

        if (! $row) {
            return response()->json(['message' => __('hseq.email_code_expired')], 422);
        }
        if (! Hash::check($data['code'], $row['code'])) {
            $row['tries']++;
            if ($row['tries'] >= self::MAX_TRIES) {
                Cache::forget($key);

                return response()->json(['message' => __('hseq.email_code_expired')], 422);
            }
            Cache::put($key, $row, now()->addMinutes(self::MINUTES));

            return response()->json(['message' => __('hseq.email_code_wrong')], 422);
        }

        // لو حد ثاني أخذ البريد في الدقائق هادي
        if (DB::table('users')->whereRaw('LOWER(email) = ?', [$row['email']])->where('id', '!=', $user->id)->exists()) {
            Cache::forget($key);

            return response()->json(['message' => __('hseq.email_taken')], 422);
        }

        $old = (string) $user->email;
        $user->email = $row['email'];
        $user->save();
        Cache::forget($key);

        DB::table('audit_logs')->insert([
            'user_id' => $user->id, 'description' => "غيّر المستخدم بريده الإلكتروني بنفسه من {$old} إلى {$row['email']}",
            'is_automatic' => false, 'at' => now(),
        ]);

        // تنبيه أمني للبريد القديم (فشل الإرسال ما يلغيش التغيير)
        if ($old !== '') {
            try {
                Mail::to($old)->send(new EmailChangedMail($user, $old, true, false));
            } catch (\Throwable $e) {
                Log::warning('فشل تنبيه البريد القديم: '.$e->getMessage());
            }
        }

        return response()->json(['message' => __('hseq.email_changed'), 'email' => $user->email]);
    }
}