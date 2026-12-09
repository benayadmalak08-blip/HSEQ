<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Concerns\ManagesUsers;
use App\Models\User;

class ListUsersController extends Controller
{
    use ManagesUsers;

    // FR-120: عرض الحسابات
    public function __invoke()
    {
        $users = User::orderBy('employee_no')->get()->map(fn ($u) => $this->userRow($u));
        return response()->json(['users' => $users]);
    }
}