<?php

namespace App\Support;

use Illuminate\Support\Facades\DB;

/**
 * مسار الجودة (FR-103 إلى FR-110، UC-19، UC-20، UC-30، UC-31، UC-56، UC-57):
 * التدقيق: منسق HSEQ – الحقل ← منسق الجودة ← مدير الإدارة ← مغلق
 * حالة عدم المطابقة: نفس المسار، وبعد الاعتماد «معتمد – قيد التنفيذ»
 * عند منسق HSEQ – الحقل حتى يقفل إجراءها بصورة إثبات.
 */
class QualityFlow
{
    /** نوع العنصر ← جدوله */
    public const TABLES = [
        'audit'         => 'audits',
        'nonconformity' => 'nonconformities',
    ];

    /** من عنده العنصر في كل مرحلة */
    public const HOLDER = [
        'SiteCoordinator' => 'SiteHSEQCoordinator',   // مُرجَع للتصحيح
        'QualityReview'   => 'QualityCoordinator',
        'ManagerApproval' => 'DepartmentManager',
        'InExecution'     => 'SiteHSEQCoordinator',   // حالة عدم المطابقة فقط: إقفال الإجراء
        'Closed'          => null,
    ];

    /** المرحلة السابقة عند الإرجاع (BR-02، FR-108) */
    public const PREVIOUS = [
        'QualityReview'   => 'SiteCoordinator',
        'ManagerApproval' => 'QualityReview',
    ];

    public static function holder(?string $stage): ?string
    {
        return $stage === null ? null : (self::HOLDER[$stage] ?? null);
    }

    public static function stagesOf(?string $role): array
    {
        return array_keys(array_filter(self::HOLDER, fn ($r) => $r !== null && $r === $role));
    }

    /** المرحلة بعد الإحالة أو الاعتماد */
    public static function next(string $type, string $stage): ?string
    {
        return match ($stage) {
            'SiteCoordinator' => 'QualityReview',
            'QualityReview'   => 'ManagerApproval',
            'ManagerApproval' => $type === 'audit' ? 'Closed' : 'InExecution',   // FR-109
            default           => null,
        };
    }

    /** الحقل-AUD-تسلسل أو الحقل-NCR-تسلسل (FR-104)، داخل المعاملة */
    public static function nextReference(string $table, string $site, string $code): string
    {
            // بالسنة زي سجل الشركة (ML-NCR-2016-01): MCX-NCR-2027-0001، والترقيم يبدا من جديد كل سنة
        $prefix = "{$site}-{$code}-".now()->year.'-';
        $last = DB::table($table)
            ->where('reference_no', 'like', $prefix . '%')
            ->lockForUpdate()
            ->orderByDesc('reference_no')
            ->value('reference_no');
        $next = $last ? ((int) substr($last, strlen($prefix))) + 1 : 1;

        return $prefix . str_pad((string) $next, 4, '0', STR_PAD_LEFT);
    }

    /** حالة عدم المطابقة متأخرة: لها موعد، وفات، ولم تُغلق (BR-07: بلا موعد = لا تأخير) */
    public static function isLate(object $ncr): bool
    {
        return $ncr->due_date !== null
            && $ncr->stage !== 'Closed'
            && $ncr->due_date < now()->toDateString();
    }

    /** سطر في المسار */
    public static function transition(string $type, int $id, ?string $from, string $to, ?int $userId, ?string $note = null): void
    {
        DB::table('stage_transitions')->insert([
            'subject_type' => $type,
            'subject_id'   => $id,
            'from_stage'   => $from,
            'to_stage'     => $to,
            'user_id'      => $userId,
            'note'         => $note,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }

    /** سطر في سجل التدقيق (FR-128) */
    public static function log(int $userId, string $description): void
    {
        DB::table('audit_logs')->insert([
            'user_id'      => $userId,
            'description'  => $description,
            'is_automatic' => false,
            'at'           => now(),
        ]);
    }

    /** محادثة حالة عدم المطابقة: تُفتح عند تسجيلها (UC-31 خطوة 4) */
    public static function openChat(int $ncrId): object
    {
        $find = fn () => DB::table('chats')
            ->where('subject_type', 'nonconformity')
            ->where('subject_id', $ncrId)
            ->first();

        if (! $chat = $find()) {
            DB::table('chats')->insertOrIgnore([
                'subject_type' => 'nonconformity',
                'subject_id'   => $ncrId,
                'opened_at'    => now(),
                'created_at'   => now(),
                'updated_at'   => now(),
            ]);
            $chat = $find();
        }

        return $chat;
    }

    /** رسالة نظام في محادثة الحالة (الإرجاع والإقفال، UC-57 خطوة 4، UC-30 خطوة 5) */
    public static function systemMessage(int $ncrId, string $stage, string $text, ?int $userId = null): void
    {
        $chat = self::openChat($ncrId);
        DB::table('messages')->insert([
            'chat_id'       => $chat->id,
            'user_id'       => $userId,
            'text'          => $text,
            'stage_at_time' => $stage,
            'is_system'     => true,
            'sent_at'       => now(),
        ]);
        DB::table('chats')->where('id', $chat->id)->update(['updated_at' => now()]);
    }
}