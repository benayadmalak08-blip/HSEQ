<?php

namespace App\Support;

/**
 * من عنده العنصر في كل مرحلة (مسار الصلاحيات).
 * نفس جدول ThreadController::HOLDER، ويُستخدم لمعرفة هل الإشعار «تم».
 */
class StageHolder
{
    public const HOLDER = [
        'Draft'           => 'SiteReportsSpecialist',
        'SiteReview'      => 'SiteHSEQCoordinator',
        'HQReview'        => 'HQReportsSpecialist',
        'HQConfirm'       => 'HQCoordinator',
        'MonitorApproval' => 'Monitor',
        'ManagerApproval' => 'DepartmentManager',
        'InExecution'     => 'HQCoordinator',
        'Closed'          => null,
    ];

    /** المراحل التي يكون فيها العنصر عند هذا الدور */
    public static function stagesOf(?string $role): array
    {
        return array_keys(array_filter(self::HOLDER, fn ($r) => $r !== null && $r === $role));
    }

    /** هل العنصر في هذه المرحلة عند هذا الدور؟ */
    public static function holds(?string $role, ?string $stage): bool
    {
        return $stage !== null && $role !== null && (self::HOLDER[$stage] ?? null) === $role;
    }
}