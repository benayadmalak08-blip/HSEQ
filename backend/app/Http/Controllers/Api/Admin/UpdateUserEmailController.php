<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Concerns\ManagesUsers;
use App\Http\Controllers\Controller;
use App\Mail\EmailChangedMail;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * تعديل البريد الإلكتروني لحساب (مدير النظام).
 * PATCH /admin/users/{user}/email   { email }
 *
 * - البريد لازم يكون صحيح ومش مستعمل في حساب ثاني.
 * - تنبعت رسالة للبريد الجديد (تأكيد) وللقديم (تنبيه أمني)، وفشل الإرسال ما يمنعش الحفظ.
 * - يتسجل في سجل التدقيق بالبريد القديم والجديد.
 */
class UpdateUserEmailController extends Controller
{
    use ManagesUsers;

    public function __invoke(Request $request, User $user): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'string', 'email:rfc', 'max:255', Rule::unique('users', 'email')->ignore($user->id)],
        ], [
            'email.unique' => 'هذا البريد مستعمل في حساب آخر.',
            'email.email' => 'صيغة البريد الإلكتروني غير صحيحة.',
        ]);

        $new = strtolower(trim($data['email']));
        $old = (string) $user->email;
        if ($new === strtolower($old)) {
            return response()->json(['message' => 'البريد الجديد هو نفسه البريد الحالي.'], 422);
        }

        $user->update(['email' => $new]);
        $this->logAction($request->user()->id, "تعديل البريد الإلكتروني لحساب {$user->employee_no} من {$old} إلى {$new}");

        $sentNew = $this->sendMail($new, new EmailChangedMail($user, $old, false));
        if ($old !== '') {
            $this->sendMail($old, new EmailChangedMail($user, $old, true));
        }

        return response()->json(['user' => $this->userRow($user), 'mail_sent' => $sentNew]);
    }
}