<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\PasswordResetRequest;
use App\Models\User;

class ListResetRequestsController extends Controller
{
    public function __invoke()
    {
        $requests = PasswordResetRequest::where('status', 'pending')
            ->orderBy('created_at')
            ->get()
            ->map(function ($r) {
                $user = User::where('employee_no', $r->employee_no)->first();
                return [
                    'id'           => $r->id,
                    'employee_no'  => $r->employee_no,
                    'name'         => $user?->name,
                    'email'        => $user?->email,
                    'requested_at' => $r->created_at,
                ];
            });

        return response()->json(['requests' => $requests]);
    }
}