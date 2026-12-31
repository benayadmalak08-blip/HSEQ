<?php

namespace App\Support;

/**
 * أسماء البنود في التقارير باللغتين: الأصل إنجليزي (نماذج الشركة)، ولو اللغة عربي تتبدّل من lang/ar/labels.php.
 * - تترجم وقت العرض والتصدير بس، والمخزّن في القاعدة (مثل الأرقام المثبّتة بعد الاعتماد) يقعد بالإنجليزي.
 * - البند اللي ما لقاش ترجمته يطلع بالإنجليزي كما هو.
 * - ما تلمسش اللي كتبه المستخدم: أي سجل فيه reference_no (بلاغ، تدقيق، عدم مطابقة) يتخطّى.
 */
class Label
{
    private static ?array $map = null;

    public static function t(?string $en): ?string
    {
        if ($en === null || app()->getLocale() !== 'ar') {
            return $en;
        }
        self::$map ??= (array) require lang_path('ar/labels.php');

        return self::$map[$en] ?? $en;
    }

    /** يترجم قيم المفاتيح label / area / title، و cols لو كانت نصوص، في أي مصفوفة متداخلة */
    public static function deep(mixed $v, int $depth = 0): mixed
    {
        if (app()->getLocale() !== 'ar' || ! is_array($v)) {
            return $v;
        }
        if ($depth > 0 && array_key_exists('reference_no', $v)) {
            return $v;   // سجل كتبه مستخدم
        }
        foreach ($v as $k => $x) {
            if (in_array($k, ['label', 'area', 'title'], true) && is_string($x)) {
                $v[$k] = self::t($x);
            } elseif ($k === 'cols' && is_array($x) && $x && count(array_filter($x, 'is_string')) === count($x)) {
                $v[$k] = array_map(fn ($c) => is_string($c) ? self::t($c) : $c, $x);
            } elseif (is_array($x)) {
                $v[$k] = self::deep($x, $depth + 1);
            }
        }

        return $v;
    }
}