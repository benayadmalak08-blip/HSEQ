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

    // UC-45 خطوة 9: إشعار منسّق HSEQ – الموقع
    public function newCase(int $caseId, string $ref, string $site): void
    {
        $users = $this->users(fn ($q) => $q->where('role', 'SiteHSEQCoordinator')->where('site_code', $site));

        foreach ($users as $u) {
            $this->send($u, $caseId, 'New', 'بلاغ جديد', "بلاغ جديد {$ref} بانتظار مراجعة منسق الموقع.");
        }
    }

    // UC-45 مسار 9أ: تنبيه عاجل للمراقب ومدير الإدارة عند LTI أو FAT
    public function urgent(int $caseId, string $ref, string $site, string $grade): void
    {
        $users = $this->users(fn ($q) => $q->whereIn('role', ['Monitor', 'DepartmentManager']));

        foreach ($users as $u) {
            $this->send($u, $caseId, 'Urgent', 'بلاغ عاجل', "بلاغ عاجل {$ref}: حالة من درجة {$grade} في الموقع {$site}.");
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

    private function send(object $user, int $caseId, string $category, string $title, string $text): void
    {
        // 1) يُحفظ في جدول الإشعارات (الجرس في التطبيق ولوحة الويب)
        DB::table('notifications')->insert([
            'user_id'      => $user->id,
            'subject_type' => 'case',
            'subject_id'   => $caseId,
            'category'     => $category,
            'text'         => $text,
            'is_read'      => false,
            'created_at'   => now(),
            'updated_at'   => now(),
        ]);

        // 2) يُرسل للهاتف بعد حفظ البلاغ نهائيًا فقط
        if ($user->fcm_token) {
            $token = $user->fcm_token;
            DB::afterCommit(fn () => $this->fcm->send($token, $title, $text, [
                'case_id'  => $caseId,
                'category' => $category,
            ]));
        }
    }
}