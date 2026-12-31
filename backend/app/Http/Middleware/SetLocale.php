<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/// لغة الخادم (الرسائل وأسماء البنود في التقارير):
/// ?lang= أولًا (نافذة اختيار لغة التصدير)، بعدين الهيدر X-Lang (الويب والهاتف)، والافتراضي العربية
class SetLocale
{
    public function handle(Request $request, Closure $next): Response
    {
        $lang = strtolower((string) ($request->query('lang') ?: $request->header('X-Lang', 'ar')));
        app()->setLocale(in_array($lang, ['ar', 'en'], true) ? $lang : 'ar');

        return $next($request);
    }
}