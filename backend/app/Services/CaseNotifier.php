<?php

namespace App\Services;

use App\Support\TableRow;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class CaseNotifier
{
    public function __construct(private Fcm $fcm)
    {
    }

    // UC-45 خطوة 9: إشعار منسّق HSEQ – الحقل
    public function newCase(int $caseId, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));

        foreach ($users as $u) {
            $this->send($u, 'case', $caseId, 'New', 'بلاغ جديد', "بلاغ جديد {$ref} بانتظار مراجعة منسق الحقل.", true);
        }
    }

    // البلاغ المُرجَع عُدّل وأُعيد إرساله ← منسّق HSEQ – الحقل
    public function resubmittedCase(int $caseId, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));

        foreach ($users as $u) {
            $this->send($u, 'case', $caseId, 'New', 'بلاغ معدَّل', "عُدّل البلاغ المُرجَع {$ref} وأُعيد إرساله لمراجعة منسق الحقل.", true);
        }
    }

    // UC-14 / FR-42: الأخصائي أكّد تنفيذ إجراء ← مدير الإدارة
    public function confirmedAction(int $caseId, string $ref): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'DepartmentManager'));

        foreach ($users as $u) {
            $this->send($u, 'case', $caseId, 'New', 'إجراء منفَّذ', "أُكّد تنفيذ إجراء في البلاغ {$ref}، بانتظار إغلاق مدير الإدارة.");
        }
    }

    // UC-12: إرجاع البلاغ أو التقرير بسبب مكتوب ← صاحبه (أخصائي التقارير – الحقل)
    public function returned(string $subjectType, int $subjectId, string $ref, int $userId, string $reason): void
    {
        $users = $this->users(fn ($q) => $q->where('id', $userId));

        foreach ($users as $u) {
            $this->send($u, $subjectType, $subjectId, 'Returned', 'عنصر مُرجَع', "أُرجع {$ref} إليك للتعديل. السبب: {$reason}", true);
        }
    }

    // UC-09 / FR-29: منسق الحقل أرسل البلاغ أو التقرير ← أخصائي التقارير – الإدارة
    public function forwarded(string $subjectType, int $subjectId, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'HQReportsSpecialist'));
        $name = ['case' => 'بلاغ', 'weekly_report' => 'تقرير أسبوعي', 'monthly_report' => 'تقرير شهري'][$subjectType] ?? 'عنصر';

        foreach ($users as $u) {
            $this->send($u, $subjectType, $subjectId, 'New', 'وارد جديد', "{$name} جديد {$ref} من الحقل {$site} بانتظار المراجعة في الإدارة.", true);
        }
    }

    // UC-45 مسار 9أ: تنبيه عاجل للمراقب ومدير الإدارة عند LTI أو FAT
    public function urgent(int $caseId, string $ref, string $site, string $grade): void
    {
        $users = $this->users(fn ($q) => $q->whereIn('role', ['Monitor', 'DepartmentManager']));

        foreach ($users as $u) {
            $this->send($u, 'case', $caseId, 'Urgent', 'بلاغ عاجل', "بلاغ عاجل {$ref}: حالة من درجة {$grade} في الحقل {$site}.");
        }
    }

    // UC-17 خطوة 7: إشعار منسّق HSEQ – الحقل بتقرير أسبوعي جديد
    public function newWeeklyReport(int $reportId, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));

        foreach ($users as $u) {
            $this->send($u, 'weekly_report', $reportId, 'New', 'تقرير أسبوعي جديد', "تقرير أسبوعي جديد {$ref} بانتظار مراجعة منسق الحقل.", true);
        }
    }

    // UC-36 خطوة 8: إشعار منسّق HSEQ – الحقل بتقرير شهري جديد
    public function newMonthlyReport(int $reportId, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));

        foreach ($users as $u) {
            $this->send($u, 'monthly_report', $reportId, 'New', 'تقرير شهري جديد', "تقرير شهري جديد {$ref} بانتظار مراجعة منسق الحقل.", true);
        }
    }

    // FR-81: رسالة جديدة في محادثة عنصر ← إشعار للدور الذي عنده العنصر في الإدارة
    public function newMessage(string $subjectType, int $subjectId, string $ref, string $role): void
    {
        $users = $this->users(fn ($q) => $q->where('role', $role));

        foreach ($users as $u) {
            $this->send($u, $subjectType, $subjectId, 'New', 'رسالة جديدة', "رسالة جديدة في محادثة {$ref}.");
        }
    }

    // FR-81: رسالة من الإدارة ← الحقل (صاحب العنصر، ومنسق الحقل في البلاغ)
    public function hqMessage(string $type, int $id, string $ref, string $site, int $ownerId): void
    {
        $users = $this->users(fn ($q) => $type === 'case'
            ? $q->where(fn ($w) => $w->where('id', $ownerId)->orWhere(fn ($x) => $x->where('role', 'SiteHSEQCoordinator')->where('site_code', $site)))
            : $q->where('id', $ownerId));

        foreach ($users as $u) {
            $this->send($u, $type, $id, 'New', 'رسالة جديدة', "رسالة جديدة من الإدارة في محادثة {$ref}.");
        }
    }

    // ---------- إغلاق الإجراءات (UC-15، FR-44، FR-45) ← أخصائي التقارير – الحقل صاحب البلاغ ----------

    public function actionClosed(int $caseId, string $ref, int $ownerId): void
    {
        foreach ($this->users(fn ($q) => $q->where('id', $ownerId)) as $u) {
            $this->send($u, 'case', $caseId, 'New', 'إجراء مغلق', "أغلق مدير الإدارة إجراءً في البلاغ {$ref}.");
        }
    }

    public function actionReturned(int $caseId, string $ref, int $ownerId, string $reason): void
    {
        foreach ($this->users(fn ($q) => $q->where('id', $ownerId)) as $u) {
            $this->send($u, 'case', $caseId, 'Returned', 'إجراء مُرجَع', "أُرجع إجراء في البلاغ {$ref} إليك. السبب: {$reason}", true);
        }
    }

    public function caseAutoClosed(int $caseId, string $ref, int $ownerId): void
    {
        foreach ($this->users(fn ($q) => $q->where('id', $ownerId)) as $u) {
            $this->send($u, 'case', $caseId, 'New', 'بلاغ مغلق', "أُغلقت كل إجراءات البلاغ {$ref}، فأُغلق البلاغ.");
        }
    }

    // ---------- مسار البلاغ في الإدارة (UC-10، UC-11، UC-12) ----------

    /** اسم العنصر في نص الإشعار */
    private const NAMES = [
        'case'                 => 'البلاغ',
        'weekly_report'        => 'التقرير الأسبوعي',
        'monthly_report'       => 'التقرير الشهري',
        'consolidated_weekly'  => 'التقرير الأسبوعي المجمّع',
        'consolidated_monthly' => 'التقرير الشهري المجمّع',
    ];

    /** من عنده البلاغ في كل مرحلة من مراحل الإدارة */
    private const HQ_HOLDER = [
        'Preparation'     => 'HQReportsSpecialist',   // التقرير المجمّع: الإعداد
        'HQReview'        => 'HQReportsSpecialist',
        'HQConfirm'       => 'HQCoordinator',
        'MonitorApproval' => 'Monitor',
        'ManagerApproval' => 'DepartmentManager',
    ];

    // UC-10: أُحيل البلاغ ← صاحب المرحلة التالية
    public function hqForwarded(int $caseId, string $ref, string $toStage, string $type = 'case'): void
    {
        $role = self::HQ_HOLDER[$toStage] ?? null;
        if (! $role) {
            return;
        }
        $name = self::NAMES[$type] ?? 'العنصر';
        $text = $toStage === 'ManagerApproval'
            ? "{$name} {$ref} بانتظار اعتمادك النهائي."
            : "{$name} {$ref} بانتظار مراجعتك.";

        foreach ($this->users(fn ($q) => $q->where('role', $role)) as $u) {
            $this->send($u, $type, $caseId, 'New', 'وارد جديد', $text, true);
        }
    }

    // UC-11: اعتمده المدير ← أخصائي التقارير – الحقل صاحب البلاغ (ينفّذ إجراءاته، FR-40)
    public function hqApproved(int $caseId, string $ref, int $ownerId, string $toStage): void
    {
        [$title, $text, $act] = $toStage === 'InExecution'
            ? ['بلاغ معتمد', "اعتُمد البلاغ {$ref}، وإجراءاته بانتظار التنفيذ.", true]
            : ['بلاغ مغلق', "اعتُمد البلاغ {$ref} وأُغلق.", false];

        foreach ($this->users(fn ($q) => $q->where('id', $ownerId)) as $u) {
            $this->send($u, 'case', $caseId, 'New', $title, $text, $act);
        }
    }

    // FR-52: اعتمد المدير التقرير ← أخصائي التقارير اللي أعدّه
    public function reportApproved(string $type, int $id, string $ref, int $ownerId): void
    {
        $name = self::NAMES[$type] ?? 'التقرير';
        foreach ($this->users(fn ($q) => $q->where('id', $ownerId)) as $u) {
            $this->send($u, $type, $id, 'New', 'تقرير معتمد', "اعتُمد {$name} {$ref}.");
        }
    }
    // طلب مساعدة من صفحة الدخول ← كل مديري النظام المفعّلين
    public function supportRequest(int $id, string $ref, string $employeeNo): void
    {
        foreach ($this->users(fn ($q) => $q->where('role', 'SystemAdmin')) as $u) {
            $this->send($u, 'support_request', $id, 'New', 'طلب مساعدة', "طلب مساعدة جديد {$ref} من الرقم الوظيفي {$employeeNo}.");
        }
    }
    // القسم 12: منسق الجودة يكتب أنشطة الجودة في التقرير المجمّع (عند الإنشاء، والتذكير من الأخصائي)
    public function qualityNeeded(int $id, string $ref, bool $reminder = false): void
    {
        $text = $reminder
            ? "تذكير: أنشطة الجودة (القسم 12) في التقرير الأسبوعي المجمّع {$ref} لم تُكتب بعد."
            : "فُتح التقرير الأسبوعي المجمّع {$ref}، اكتب أنشطة الجودة (القسم 12).";
        foreach ($this->users(fn ($q) => $q->where('role', 'QualityCoordinator')) as $u) {
            $this->send($u, 'consolidated_weekly', $id, $reminder ? 'Urgent' : 'New', 'أنشطة الجودة', $text);
        }
    }

    // منسق الجودة كتب أنشطة الجودة ← أخصائي التقارير – الإدارة اللي أنشأ التقرير يكمّل
    public function qualityWritten(int $id, string $ref, int $ownerId): void
    {
        foreach ($this->users(fn ($q) => $q->where('id', $ownerId)) as $u) {
            $this->send($u, 'consolidated_weekly', $id, 'New', 'أنشطة الجودة',
                "كتب منسق الجودة أنشطة الجودة (القسم 12) في التقرير {$ref}، ويمكنك استكمال التقرير.", true);
        }
    }

    // FR-72: اعتُمدت تقارير كل الحقول للفترة ← أخصائي التقارير – الإدارة (الأسبوعي والشهري)
    public function allSitesApproved(string $ref, string $weekText, ?int $consolidatedId, string $type = 'consolidated_weekly'): void
    {
        $kind = $type === 'consolidated_monthly' ? 'الشهري' : 'الأسبوعي';
        $text = $consolidatedId
            ? "اعتُمدت تقارير الحقول كلها {$weekText}، والتقرير المجمّع {$ref} جاهز للإكمال."
            : "اعتُمدت تقارير الحقول كلها {$weekText}، ويمكنك إنشاء التقرير {$kind} المجمّع {$ref}.";
        foreach ($this->users(fn ($q) => $q->where('role', 'HQReportsSpecialist')) as $u) {
            $consolidatedId
                ? $this->send($u, $type, $consolidatedId, 'New', 'تقارير الحقول جاهزة', $text, true)
                : $this->sendPlain($u, 'New', 'تقارير الحقول جاهزة', $text);
        }
    }

    // UC-12: أُرجع البلاغ ← صاحب المرحلة السابقة (FR-30: إشعار لهاتف منسق الحقل)
    public function hqReturned(int $caseId, string $ref, string $toStage, string $site, ?int $claimedBy, string $reason, string $type = 'case'): void
    {
        $name = self::NAMES[$type] ?? 'العنصر';
        $users = match (true) {
            $toStage === 'SiteReview' => $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site)),
            // رجع للأخصائي اللي استلمه
            $toStage === 'HQReview' && $claimedBy !== null => $this->users(fn ($q) => $q->where('id', $claimedBy)),
            default => $this->users(fn ($q) => $q->where('role', self::HQ_HOLDER[$toStage] ?? '-')),
        };

        foreach ($users as $u) {
            $this->send($u, $type, $caseId, 'Returned', 'عنصر مُرجَع', "أُرجع {$name} {$ref} إليك. السبب: {$reason}", true);
        }
    }

    // ---------- مسار الجودة (UC-19، UC-31، UC-20، UC-56، UC-57) ----------

    private const QUALITY_NAME = ['audit' => 'تدقيق', 'nonconformity' => 'حالة عدم مطابقة'];

    // منسق HSEQ – الحقل سجّل تدقيقًا أو حالة، أو صحّح المُرجَع ← منسق الجودة
    public function qualitySubmitted(string $type, int $id, string $ref, string $site, bool $resubmitted = false): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'QualityCoordinator'));
        $name = self::QUALITY_NAME[$type];
        $text = $resubmitted
            ? "صُحّح {$name} المُرجَع {$ref} من الحقل {$site} وأُعيد إرساله لمراجعة منسق الجودة."
            : "{$name} جديد {$ref} من الحقل {$site} بانتظار مراجعة منسق الجودة.";

        foreach ($users as $u) {
            $this->send($u, $type, $id, 'New', $resubmitted ? 'عنصر مصحَّح' : 'وارد جودة جديد', $text, true);
        }
    }

    // منسق الجودة أحال ← مدير الإدارة
    public function qualityForwarded(string $type, int $id, string $ref): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'DepartmentManager'));
        $name = self::QUALITY_NAME[$type];

        foreach ($users as $u) {
            $this->send($u, $type, $id, 'New', 'بانتظار الاعتماد', "{$name} {$ref} بانتظار اعتماد مدير الإدارة.", true);
        }
    }

    // مدير الإدارة اعتمد ← منسق HSEQ – الحقل (الحالة تنتظر إقفال إجرائها، والتدقيق للاطلاع)
    public function qualityApproved(string $type, int $id, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));
        [$title, $text, $act] = $type === 'audit'
            ? ['تدقيق معتمد', "اعتُمد التدقيق {$ref} وأُغلق.", false]
            : ['حالة معتمدة', "اعتُمدت حالة عدم المطابقة {$ref}، وهي بانتظار إقفال إجرائها بصورة إثبات.", true];

        foreach ($users as $u) {
            $this->send($u, $type, $id, 'New', $title, $text, $act);
        }
    }

    // UC-57: إرجاع ← منسق HSEQ – الحقل (إشعار للهاتف، مسار 3أ) أو منسق الجودة
    public function qualityReturned(string $type, int $id, string $ref, string $site, string $toStage, string $reason): void
    {
        $users = $toStage === 'SiteCoordinator'
            ? $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site))
            : $this->users(fn ($q) => $q->where('role', 'QualityCoordinator'));
        $name = self::QUALITY_NAME[$type];

        foreach ($users as $u) {
            $this->send($u, $type, $id, 'Returned', 'عنصر مُرجَع', "أُرجع {$name} {$ref} إليك للتصحيح. السبب: {$reason}", true);
        }
    }

    // رسالة من الإدارة في محادثة حالة عدم المطابقة ← منسق HSEQ – الحقل
    public function newSiteMessage(string $type, int $id, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));

        foreach ($users as $u) {
            $this->send($u, $type, $id, 'New', 'رسالة جديدة', "رسالة جديدة في محادثة {$ref}.");
        }
    }

    private function users(callable $filter): Collection
    {
        $q = DB::table('users')->select('id', 'fcm_token');
        $filter($q);
        if (TableRow::has('users', 'is_active')) {
            $q->where('is_active', true);
        }

        return $q->get();
    }

    /**
     * $subjectType: نوع العنصر الذي يفتحه الإشعار (case أو weekly_report أو monthly_report ...)
     */
    private function send(object $user, string $subjectType, int $subjectId, string $category, string $title, string $text, bool $needsAction = false): void
    {
        // 1) يُحفظ في جدول الإشعارات (الجرس في تطبيق الهاتف ولوحة التحكم)
        $row = [
            'user_id'      => $user->id,
            'subject_type' => $subjectType,
            'subject_id'   => $subjectId,
            'category'     => $category,
            'text'         => $text,
            'is_read'      => false,
            'created_at'   => now(),
            'updated_at'   => now(),
        ];
        // يطلب تصرّفًا: يبقى «يحتاج تصرفك» ما دام العنصر في مرحلة المستلم
        if (TableRow::has('notifications', 'needs_action')) {
            $row['needs_action'] = $needsAction;
        }
        DB::table('notifications')->insert($row);

        // 2) يُرسل للهاتف بعد حفظ العملية نهائيًا فقط
        if ($user->fcm_token) {
            $token = $user->fcm_token;
            $data = $subjectType === 'case'
                ? ['case_id' => $subjectId]          // كما كان، حتى لا يتغير ما يقرأه التطبيق
                : ['subject_type' => $subjectType, 'subject_id' => $subjectId];
            $data['category'] = $category;

            DB::afterCommit(fn () => $this->fcm->send($token, $title, $text, $data));
        }
    }

    /** إشعار من غير عنصر يفتحه (مثل: التقرير المجمّع ما تنشأش بعد) */
    private function sendPlain(object $user, string $category, string $title, string $text): void
    {
        $row = [
            'user_id' => $user->id, 'subject_type' => null, 'subject_id' => null,
            'category' => $category, 'text' => $text, 'is_read' => false,
            'created_at' => now(), 'updated_at' => now(),
        ];
        if (TableRow::has('notifications', 'needs_action')) {
            $row['needs_action'] = false;
        }
        DB::table('notifications')->insert($row);
    }
}