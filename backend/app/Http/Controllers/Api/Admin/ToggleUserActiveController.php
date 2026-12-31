<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\ManagesUsers;
use App\Mail\AccountStatusMail;
use App\Models\User;
use Illuminate\Http\Request;

class ToggleUserActiveController extends Controller
{
    use ManagesUsers;

    // FR-115, 116, 118, 122, 123, 124: تعطيل/تفعيل حساب، وبعدها رسالة لصاحبه على بريده
    public function __invoke(Request $request, User $user)
    {
        $actor = $request->user();
        $data = $request->validate([
            'is_active' => ['required', 'boolean'],
            'reason'    => ['nullable', 'string', 'max:255'],
        ]);

        if ($user->id === $actor->id) {
            return response()->json(['message' => 'لا يمكنك تعطيل حسابك.'], 403);
        }

        if (! $data['is_active']) {
            if ($user->role === 'SystemAdmin') {
                $activeAdmins = User::where('role', 'SystemAdmin')->where('is_active', true)->count();
                if ($activeAdmins <= 1) {
                    return response()->json(['message' => 'لا يمكن تعطيل آخر حساب مدير نظام مفعّل.'], 409);
                }
                if (empty($data['reason'])) {
                    return response()->json(['message' => 'يجب كتابة سبب عند تعطيل حساب مدير نظام.'], 422);
                }
                if ($user->last_login_at && $user->last_login_at->gt(now()->subDays(28))) {
                    return response()->json(['message' => 'لا يمكن تعطيل حساب مدير نظام إلا بعد 28 يومًا من آخر دخول.'], 409);
                }
            }
            if ($this->isLastActiveOfRole($user)) {
                return response()->json(['message' => 'لا يمكن تعطيل آخر حساب مفعّل بهذا الدور.'], 409);
            }
        }

        // عند التفعيل: أخصائي واحد ومنسق واحد مفعّلان لكل حقل
        if ($data['is_active'] && ! $user->is_active && ($taken = $this->siteSlotTaken($user->role, $user->site_code, $user->id))) {
            return $taken;
        }

        $changed = (bool) $user->is_active !== (bool) $data['is_active'];
        $user->update(['is_active' => $data['is_active']]);
        $verb = $data['is_active'] ? 'تفعيل' : 'تعطيل';
        $this->logAction($actor->id, "{$verb} حساب {$user->employee_no}" . (!empty($data['reason']) ? " — {$data['reason']}" : ''));

        // نبلّغ صاحب الحساب بالبريد (لو الحالة فعلًا تغيّرت). فشل الإرسال ما يمنعش العملية
        $sent = $changed && $user->email ? $this->sendMail($user->email, new AccountStatusMail($user, (bool) $data['is_active'])) : false;

        return response()->json(['user' => $this->userRow($user), 'mail_sent' => $sent]);
    }
}