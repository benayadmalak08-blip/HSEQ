<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\ManagesUsers;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class UpdateUserRoleController extends Controller
{
    use ManagesUsers;

    // FR-117, 118: تعديل دور حساب
    public function __invoke(Request $request, User $user)
    {
        $actor = $request->user();
        $data = $request->validate([
            'role'      => ['required', Rule::in($this->roles)],
            // الحقل لازم يكون موجود ومفعّل
            'site_code' => ['nullable', 'string', Rule::exists('sites', 'code')->where('is_active', true)],
        ]);

        if ($user->id === $actor->id) {
            return response()->json(['message' => 'لا يمكنك تعديل دور حسابك.'], 403);
        }
        if (in_array($data['role'], $this->siteRoles) && empty($data['site_code'])) {
            return response()->json(['message' => 'يجب تحديد الحقل لهذا الدور.'], 422);
        }
        if (! in_array($data['role'], $this->siteRoles)) {
            $data['site_code'] = null;
        }
        if ($user->is_active && $data['role'] !== $user->role && $this->isLastActiveOfRole($user)) {
            return response()->json(['message' => 'لا يمكن تغيير دور آخر حساب مفعّل بهذا الدور.'], 409);
        }

        // أخصائي واحد ومنسق واحد مفعّلان لكل حقل (يُفحص لو تغيّر الدور أو الحقل)
        $changed = $data['role'] !== $user->role || $data['site_code'] !== $user->site_code;
        if ($user->is_active && $changed && ($taken = $this->siteSlotTaken($data['role'], $data['site_code'], $user->id))) {
            return $taken;
        }

        $user->update(['role' => $data['role'], 'site_code' => $data['site_code']]);
        $this->logAction($actor->id, "تعديل دور حساب {$user->employee_no} إلى {$data['role']}");

        return response()->json(['user' => $this->userRow($user)]);
    }
}