<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\ManagesUsers;
use App\Mail\WelcomeAccountMail;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class CreateUserController extends Controller
{
    use ManagesUsers;

    // FR-111..114: إضافة حساب، والنظام يبعت كلمة المرور الأولى لبريد الموظف
    public function __invoke(Request $request)
    {
        $data = $request->validate([
            'employee_no'   => ['required', 'string', 'unique:users,employee_no'],
            'name'          => ['required', 'string', 'max:100'],
            'first_name_en' => ['required', 'string', 'max:50'],
            'email'         => ['required', 'email', 'unique:users,email'],
            'role'          => ['required', Rule::in($this->roles)],
            // الحقل لازم يكون موجود ومفعّل (الحقل الموقوف ما يتربطش بيه موظف جديد)
            'site_code'     => ['nullable', 'string', Rule::exists('sites', 'code')->where('is_active', true)],
        ]);

        if (in_array($data['role'], $this->siteRoles) && empty($data['site_code'])) {
            return response()->json(['message' => 'يجب تحديد الحقل لهذا الدور.'], 422);
        }
        if (! in_array($data['role'], $this->siteRoles)) {
            $data['site_code'] = null;
        }
        // أخصائي واحد ومنسق واحد مفعّلان لكل حقل
        if ($taken = $this->siteSlotTaken($data['role'], $data['site_code'] ?? null)) {
            return $taken;
        }

        // كلمة مرور أولى عشوائية (حروف وأرقام)، تُرسل لبريد الموظف ولا يراها مدير النظام
        $initial = Str::password(10, true, true, false, false);

        $user = User::create([
            ...$data,
            'password'             => $initial,
            'is_active'            => true,
            'must_change_password' => true,
        ]);

        $sent = $this->sendMail($user->email, new WelcomeAccountMail($user, $initial));
        $this->logAction($request->user()->id, "إضافة حساب {$user->employee_no}");

        return response()->json([
            'user'      => $this->userRow($user),
            'mail_sent' => $sent,   // false = الإيميل ما انبعتش (الموظف يقدر يستخدم «نسيت كلمة المرور»)
        ], 201);
    }
}