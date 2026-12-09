<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Support\Facades\DB;

class ListAuditLogsController extends Controller
{
    // عرض سجل التدقيق (الأحدث أولًا، مقسّم صفحات)
    public function __invoke()
    {
        $logs = DB::table('audit_logs')
            ->leftJoin('users', 'audit_logs.user_id', '=', 'users.id')
            ->select(
                'audit_logs.id',
                'audit_logs.description',
                'audit_logs.is_automatic',
                'audit_logs.at',
                'users.name as user_name',
                'users.employee_no'
            )
            ->orderByDesc('audit_logs.at')
            ->paginate(30);

        return response()->json($logs);
    }
}