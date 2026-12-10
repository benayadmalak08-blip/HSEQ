<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ListAuditLogsController extends Controller
{
    // UC-27 وFR-129: عرض سجل التدقيق للقراءة فقط، من الأحدث إلى الأقدم، مع البحث والتصفية
    public function __invoke(Request $request)
    {
        $request->validate([
            'q'    => ['nullable', 'string', 'max:100'],
            'kind' => ['nullable', 'in:auto,manual'],
            'from' => ['nullable', 'date'],
            'to'   => ['nullable', 'date', 'after_or_equal:from'],
        ]);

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
            // البحث في وصف العملية أو اسم المنفّذ أو رقمه الوظيفي
            ->when($request->q, function ($query, $q) {
                $query->where(function ($w) use ($q) {
                    $w->where('audit_logs.description', 'like', "%{$q}%")
                      ->orWhere('users.name', 'like', "%{$q}%")
                      ->orWhere('users.employee_no', 'like', "%{$q}%");
                });
            })
            // التصفية: عمليات النظام الآلية أو عمليات المستخدمين
            ->when($request->kind, fn ($query, $k) => $query->where('audit_logs.is_automatic', $k === 'auto'))
            // التصفية بالفترة
            ->when($request->from, fn ($query, $d) => $query->whereDate('audit_logs.at', '>=', $d))
            ->when($request->to, fn ($query, $d) => $query->whereDate('audit_logs.at', '<=', $d))
            ->orderByDesc('audit_logs.at')
            ->orderByDesc('audit_logs.id')
            ->paginate(30);

        return response()->json($logs);
    }
}