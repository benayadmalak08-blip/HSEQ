<?php

namespace App\Support;

use Illuminate\Support\Facades\DB;

/**
 * القسم 2 «Audits and Assessments» في التقرير الأسبوعي المجمّع (MOG-HSEQ-Weekly):
 * يُعبَّأ آليًا من وحدة الجودة لكل الحقول، بنفس تقسيم ملفات الشركة:
 * - HSE Management Data: التدقيقات حسب المجال، الشركة / المقاول
 * - HSEQ KPIs: LE17 الداخلية، LE18 الخارجية، LA69 حالات عدم المطابقة الصادرة، LA70 المقفلة
 * - Tableau de bord: عدم المطابقة raised / closed / outstanding
 *
 * يُحسب كل تدقيق تاريخه داخل الفترة ما عدا المُرجَع للتصحيح (بياناته قيد التصحيح).
 * ويُستعمل أيضًا للتقرير الشهري المجمّع بتمرير بداية الشهر ونهايته.
 */
class QualityFigures
{
    public const DISCIPLINES = ['Safety', 'Health', 'Environment', 'ProcessSafety', 'Quality', 'Integrated'];

    public static function period(string $from, string $to): array
    {
        $audits = DB::table('audits as a')
            ->join('sites as s', 's.code', '=', 'a.site_code')
            ->whereBetween('a.audit_date', [$from, $to])
            ->where('a.stage', '!=', 'SiteCoordinator')
            ->orderBy('a.audit_date')
            ->orderBy('a.id')
            ->get(['a.id', 'a.reference_no', 'a.site_code', 's.name as site', 'a.type', 'a.discipline',
                'a.auditee', 'a.topic', 'a.audit_date', 'a.stage']);

        $ncrIds = fn () => DB::table('nonconformities as n')->join('audits as a', 'a.id', '=', 'n.audit_id');

        // عدد حالات كل تدقيق في القائمة
        $perAudit = DB::table('nonconformities')
            ->whereIn('audit_id', $audits->pluck('id'))
            ->selectRaw('audit_id, COUNT(*) as c')
            ->groupBy('audit_id')
            ->pluck('c', 'audit_id');

        // جدول المجالات: لكل مجال عدد تدقيقات الشركة والمقاول (المنفّذة)
        $byDiscipline = [];
        foreach (self::DISCIPLINES as $d) {
            $rows = $audits->where('discipline', $d);
            $byDiscipline[$d] = [
                'company'    => $rows->where('auditee', 'Company')->count(),
                'contractor' => $rows->where('auditee', 'Contractor')->count(),
            ];
        }
        $unspecified = $audits->whereNull('discipline')->count();   // سجلات قديمة بلا مجال

        $toEnd = $to . ' 23:59:59';

        return [
            'from'   => $from,
            'to'     => $to,
            'audits' => $audits->map(fn ($a) => [
                'reference_no'    => $a->reference_no,
                'site_code'       => $a->site_code,
                'site'            => $a->site,
                'type'            => $a->type,
                'discipline'      => $a->discipline,
                'auditee'         => $a->auditee,
                'topic'           => $a->topic,
                'audit_date'      => $a->audit_date,
                'stage'           => $a->stage,
                'nonconformities' => (int) ($perAudit[$a->id] ?? 0),
            ])->values(),
            'totals' => [
                'internal'     => $audits->where('type', 'Internal')->count(),    // LE17
                'external'     => $audits->where('type', 'External')->count(),    // LE18
                'by_discipline' => $byDiscipline,
                'unspecified'  => $unspecified,
                'sites_audited' => $audits->pluck('site_code')->unique()->count(),
                'sites_total'  => DB::table('sites')->where('is_active', true)->count(),
            ],
            'nonconformities' => [
                // LA69: سُجّلت في الفترة
                'issued' => $ncrIds()->whereBetween('n.created_at', [$from, $toEnd])->count(),
                // LA70: أُقفل إجراؤها في الفترة
                'closed' => $ncrIds()->whereBetween('n.closed_at', [$from, $to])->count(),
                // مفتوحة في آخر الفترة
                'outstanding' => $ncrIds()->where('n.created_at', '<=', $toEnd)
                    ->where(fn ($q) => $q->whereNull('n.closed_at')->orWhere('n.closed_at', '>', $to))
                    ->count(),
                // متأخرة في آخر الفترة (لها موعد فات ولم تُقفل قبله)
                'late' => $ncrIds()->where('n.created_at', '<=', $toEnd)
                    ->whereNotNull('n.due_date')->where('n.due_date', '<', $to)
                    ->where(fn ($q) => $q->whereNull('n.closed_at')->orWhere('n.closed_at', '>', $to))
                    ->count(),
            ],
        ];
    }
}