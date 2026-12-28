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
     * $subjectType: نوع العنصر الذي يفتحه الإشعار (case أو weekly_report أو monthly_report)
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
}