<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/// لغة رسائل الخادم من الهيدر X-Lang (ar أو en)، والافتراضي العربية
class SetLocale
{
    public function handle(Request $request, Closure $next): Response
    {
        $lang = strtolower((string) $request->header('X-Lang', 'ar'));
        app()->setLocale(in_array($lang, ['ar', 'en'], true) ? $lang : 'ar');

        return $next($request);
    }
}