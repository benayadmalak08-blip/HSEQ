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

    // FR-111..114: إضافة حساب (كلمة عشوائية + إيميل ترحيب)
    public function __invoke(Request $request)
    {
        $data = $request->validate([
            'employee_no'   => ['required', 'string', 'unique:users,employee_no'],
            'name'          => ['required', 'string', 'max:100'],
            'first_name_en' => ['required', 'string', 'max:50'],
            'email'         => ['required', 'email', 'unique:users,email'],
            'role'          => ['required', Rule::in($this->roles)],
            'site_code'     => ['nullable', 'string', 'exists:sites,code'],
        ]);

        if (in_array($data['role'], $this->siteRoles) && empty($data['site_code'])) {
            return response()->json(['message' => 'يجب تحديد الحقل لهذا الدور.'], 422);
        }
        if (! in_array($data['role'], $this->siteRoles)) {
            $data['site_code'] = null;
        }

        $initial = Str::password(10, true, true, false, false);

        $user = User::create([
            ...$data,
            'password'             => $initial,
            'is_active'            => true,
            'must_change_password' => true,
        ]);

        $this->sendMail($user->email, new WelcomeAccountMail($user, $initial));
        $this->logAction($request->user()->id, "إضافة حساب {$user->employee_no}");

        return response()->json(['user' => $this->userRow($user)], 201);
    }
}