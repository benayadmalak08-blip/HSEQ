<?php

namespace App\Support;

// مصفوفة 5×5 حسب SRS: منخفض 1–4، متوسط 5–10، عالٍ 12–25
class RiskLevel
{
    public static function score(int $likelihood, int $severity): int
    {
        return $likelihood * $severity;
    }

    public static function level(int $score): string
    {
        return $score <= 4 ? 'Low' : ($score <= 10 ? 'Medium' : 'High');
    }
}