<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/// يسمح فقط للأدوار المذكورة: ->middleware('role:SiteReportsSpecialist,SiteHSEQCoordinator')
class RoleOnly
{
    public function handle(Request $request, Closure $next, string ...$roles): Response
    {
        if (! in_array($request->user()?->role, $roles, true)) {
            return response()->json(['message' => __('hseq.no_permission')], 403);
        }

        return $next($request);
    }
}