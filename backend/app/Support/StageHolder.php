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
        'Preparation'     => 'HQReportsSpecialist',   // التقرير المجمّع
        'HQReview'        => 'HQReportsSpecialist',
        'HQConfirm'       => 'HQCoordinator',
        'MonitorApproval' => 'Monitor',
        'ManagerApproval' => 'DepartmentManager',
        'InExecution'     => 'HQCoordinator',
        'Closed'          => null,
    ];

    /** المراحل التي يكون فيها العنصر عند هذا الدور (البلاغات والتقارير + الجودة) */
    public static function stagesOf(?string $role): array
    {
        return array_values(array_unique(array_merge(
            array_keys(array_filter(self::HOLDER, fn ($r) => $r !== null && $r === $role)),
            QualityFlow::stagesOf($role),
        )));
    }

    /** هل العنصر في هذه المرحلة عند هذا الدور؟ (التدقيق وحالة عدم المطابقة لهما مسار الجودة) */
    public static function holds(?string $role, ?string $stage, ?string $type = null): bool
    {
        if ($stage === null || $role === null) {
            return false;
        }
        if (isset(QualityFlow::TABLES[$type ?? ''])) {
            return QualityFlow::holder($stage) === $role;
        }

        return (self::HOLDER[$stage] ?? null) === $role;
    }
}