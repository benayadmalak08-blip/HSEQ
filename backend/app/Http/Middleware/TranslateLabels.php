<?php

namespace App\Http\Middleware;

use App\Support\Label;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/// لو اللغة عربي: أسماء البنود (label / title / area) في كل ردود الـ API تطلع بالعربي
/// — نفس الشي للويب والهاتف، بدون ما نلمس كل كنترولر. المخزّن في القاعدة يقعد بالإنجليزي.
class TranslateLabels
{
    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);

        if (app()->getLocale() === 'ar' && $response instanceof JsonResponse && $response->isSuccessful()) {
            $data = $response->getData(true);
            if (is_array($data)) {
                $response->setData(Label::deep($data));
            }
        }

        return $response;
    }
}