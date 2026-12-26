import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/drafts.dart';
import '../../core/lookups.dart';
import '../../core/my_cases.dart';
import '../../core/sync.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import 'case_draft.dart';
import 'photos_card.dart';
import 'risk_matrix.dart';
import 'type_sheet.dart';

/// «مراجعة قبل الإرسال» ثم الإرسال، أو الحفظ «بانتظار المزامنة» بلا اتصال
class ReviewScreen extends StatefulWidget {
  final CaseDraft draft;
  final Lookups lookups;

  const ReviewScreen({super.key, required this.draft, required this.lookups});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _sending = false;

  CaseDraft get d => widget.draft;

  String _name(List<LookupItem> items, int? id) {
    for (final i in items) {
      if (i.id == id) return i.name;
    }
    return '—';
  }

  String _date(DateTime v) => DateFormat('yyyy-MM-dd').format(v);

  String _num(double? v) => v == null
      ? '—'
      : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());
  Future<void> _send() async {
    setState(() => _sending = true);
    final isResubmit = d.resubmitId != null;
    try {
      final data = isResubmit
          ? await CaseSender.resubmit(d)
          : await CaseSender.send(d);
      // كان مسودة محفوظة: تُحذف من الهاتف بعد الإرسال
      if (!isResubmit) await Drafts.instance.remove(d.clientId);
      MyCases.instance.refresh();
      if (!mounted) return;
      await _showSent(
        ref: data['reference_no']?.toString() ?? '—',
        level: data['risk_level']?.toString(),
      );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      // UC-06 مسار 7أ: البلاغ الجديد فقط يُحفظ «بانتظار المزامنة»
      if (!isResubmit && Api.isNetworkError(e)) {
        await Drafts.instance.save(d, 'pending');
        if (!mounted) return;
        await _showQueued();
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(Api.isNetworkError(e)
              ? tr('ret.need_net')
              : (Api.serverMessage(e) ?? tr('login.error_generic'))),
        ));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _showQueued() => _dialog(
    icon: Icons.cloud_upload_outlined,
    iconColor: const Color(0xFFE0A030),
    title: tr('sync.queued_title'),
    body: [
      Text(
        tr('sync.queued'),
        textAlign: TextAlign.center,
        style: TextStyle(color: Pal.of(context).text, fontSize: 13.5),
      ),
    ],
  );

  Future<void> _showSent({required String ref, String? level}) {
    final pal = Pal.of(context);
    return _dialog(
      icon: Icons.check_circle_rounded,
      iconColor: const Color(0xFF34C17B),
      title: tr('report.sent_title'),
      body: [
        Text(tr('report.ref_no'),
            style: TextStyle(color: pal.muted, fontSize: 12.5)),
        const SizedBox(height: 4),
        SelectableText(
          ref,
          style: TextStyle(
            color: pal.gold,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tr('report.stage_site'),
          textAlign: TextAlign.center,
          style: TextStyle(color: pal.text, fontSize: 13.5),
        ),
        if (level != null) ...[
          const SizedBox(height: 8),
          Text(
            '${tr('report.risk_level')}: ${tr('risk.$level')}',
            style: TextStyle(
              color: riskColor(level),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _dialog({
    required IconData icon,
    required Color iconColor,
    required String title,
    required List<Widget> body,
  }) {
    final pal = Pal.of(context);
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: pal.goldBorder),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 56),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: pal.text,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            ...body,
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(foregroundColor: pal.gold),
            child: Text(
              tr('common.ok'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final l = widget.lookups;
    final isInc = d.type == 'INC';
    final score = d.riskScore;
    final inc = d.incident;
    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            // الرأس
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed:
                    _sending ? null : () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: pal.text, size: 24),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          tr('report.review_title'),
                          style: TextStyle(
                            color: pal.text,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(caseTypeIcon(d.type),
                                color: pal.gold, size: 15),
                            const SizedBox(width: 5),
                            Text(
                              tr('type.${d.type}'),
                              style: TextStyle(
                                color: pal.gold,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                children: [
                  if (isInc)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kErrLine.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: kErrLine.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        tr('report.inc_soon'),
                        style: TextStyle(color: pal.text, fontSize: 13),
                      ),
                    ),

                  SectionTitle(tr('report.sec_event')),
                  _Rows(rows: [
                    (tr('report.domain'),
                    tr('pillar.${d.domain.toLowerCase()}')),
                    (tr('report.date'), _date(d.eventAt)),
                    (tr('report.time'), DateFormat('HH:mm').format(d.eventAt)),
                    (tr('report.event_site'), d.eventSite),
                    (tr('report.location'), d.location),
                    (
                    tr('report.sec_location'),
                    d.lat == null
                        ? '—'
                        : '${d.lat!.toStringAsFixed(6)}, ${d.lng!.toStringAsFixed(6)}'
                    ),
                  ]),

                  SectionTitle(tr('report.sec_details')),
                  _Rows(rows: [
                    (tr('report.equipment'), d.equipment),
                    (tr('report.contractor'), d.contractorName),
                    (tr('report.activity'), d.activity),
                    (tr('report.event_dept'),
                    _name(l.departments, d.eventDepartmentId)),
                    (tr('report.title'), d.title),
                    if (d.description.trim().isNotEmpty)
                      (tr('report.description'), d.description),
                    if (!isInc)
                      (tr('report.potential'), d.potentialOutcome),
                    if (d.immediateAction.trim().isNotEmpty)
                      (tr('report.immediate'), d.immediateAction),
                  ]),
                  // تفاصيل الحادث (FR-17)
                  if (isInc) ...[
                    SectionTitle(tr('inc.sec_title')),
                    _Rows(rows: [
                      (tr('inc.type'), inc.incidentType ?? '—'),
                      if (inc.incidentType == 'Oil leak')
                        (
                        tr('inc.qty_bbl'),
                        '${_num(inc.qtyBbl)} ${tr('inc.u_bbl')}'
                        ),
                      if (inc.incidentType == 'Environmental incident')
                        (tr('inc.spilled'), inc.spilledMaterial ?? '—'),
                      if (inc.incidentType == 'Gas leak')
                        (
                        tr('inc.gas_qty'),
                        '${_num(inc.gasMmscf)} ${tr('inc.u_mmscf')}'
                        ),
                      (
                      tr('inc.harm_q'),
                      inc.harmType == null
                          ? '—'
                          : tr('inc.harm.${inc.harmType}')
                      ),
                      if (inc.harmed) ...[
                        (tr('inc.injured_cat'), inc.injuredCategory ?? '—'),
                        (
                        tr(inc.harmType == 'Injury'
                            ? 'inc.grade'
                            : 'inc.illness_class'),
                        inc.gradeOrClass ?? '—'
                        ),
                        (
                        tr(inc.harmType == 'Injury'
                            ? 'inc.injury_kind'
                            : 'inc.illness_kind'),
                        inc.injuryKind ?? '—'
                        ),
                        if (inc.needsDays)
                          (
                          tr('inc.lost_days'),
                          '${inc.lostDays ?? '—'} ${tr('inc.u_days')}'
                          ),
                      ],
                      (
                      tr('inc.shutdown_q'),
                      inc.causedShutdown == null
                          ? '—'
                          : tr(inc.causedShutdown!
                          ? 'common.yes'
                          : 'inc.no')
                      ),
                      if (inc.causedShutdown == true) ...[
                        (tr('inc.shutdown_type'), inc.shutdownType),
                        (
                        tr('inc.shutdown_hours'),
                        '${_num(inc.shutdownHours)} ${tr('inc.u_hours')}'
                        ),
                      ],
                      (tr('inc.function'), inc.function ?? '—'),
                      (tr('inc.immediate_cause'), inc.immediateCause ?? '—'),
                      if (inc.causeExplanation.trim().isNotEmpty)
                        (tr('inc.cause_expl'), inc.causeExplanation),
                    ]),
                  ],
                  if (d.photos.isNotEmpty) ...[
                    SectionTitle(tr('report.sec_photos')),
                    AppCard(
                      child: PhotosCard(
                        photos: d.photos,
                        readOnly: true,
                        onAdd: (_) {},
                        onRemove: (_) {},
                      ),
                    ),
                  ],

                  SectionTitle(tr('report.sec_classify')),
                  _Rows(rows: [
                    (
                    tr('report.golden_rule'),
                    d.goldenRuleId == null
                        ? tr('report.golden_none')
                        : _name(l.goldenRules, d.goldenRuleId)
                    ),
                    (tr('report.department'),
                    _name(l.departments, d.departmentId)),
                  ]),

                  SectionTitle(tr('report.sec_risk')),
                  if (score != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: riskColor(riskLevel(score))
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: riskColor(riskLevel(score))
                              .withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${tr('report.likelihood')} ${d.likelihood} × '
                                  '${tr('report.severity')} ${d.severity}',
                              style:
                              TextStyle(color: pal.text, fontSize: 13.5),
                            ),
                          ),
                          Text(
                            '$score · ${tr('risk.${riskLevel(score)}')}',
                            style: TextStyle(
                              color: riskColor(riskLevel(score)),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (d.actions.isNotEmpty) ...[
                    SectionTitle(tr('report.sec_actions')),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < d.actions.length; i++) ...[
                            if (i > 0) Divider(color: pal.border),
                            Text(
                              d.actions[i].description,
                              style: TextStyle(
                                color: pal.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${tr('action.${d.actions[i].type}')} · '
                                  '${_name(l.departments, d.actions[i].departmentId)} · '
                                  '${d.actions[i].dueDate == null ? '—' : _date(d.actions[i].dueDate!)}',
                              style:
                              TextStyle(color: pal.muted, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // تعديل / إرسال
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: pal.bg,
                border: Border(top: BorderSide(color: pal.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _sending
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: pal.text,
                          side: BorderSide(color: pal.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          tr('report.edit'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _sending ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kBronze,
                          foregroundColor: kBronzeInk,
                          disabledBackgroundColor:
                          kBronze.withValues(alpha: 0.35),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _sending
                            ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: kBronzeInk,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(tr('report.sending')),
                          ],
                        )
                            : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.send_rounded, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              d.resubmitId != null ? tr('ret.resend') : tr('report.send'),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// أسطر «اسم الحقل: القيمة» داخل بطاقة
class _Rows extends StatelessWidget {
  final List<(String, String)> rows;

  const _Rows({required this.rows});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: pal.border),
              ),
            Text(rows[i].$1,
                style: TextStyle(color: pal.muted, fontSize: 12)),
            const SizedBox(height: 3),
            Text(
              rows[i].$2.trim().isEmpty ? '—' : rows[i].$2,
              style: TextStyle(
                color: pal.text,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}