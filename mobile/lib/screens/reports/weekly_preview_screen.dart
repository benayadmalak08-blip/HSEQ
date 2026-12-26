import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import 'weekly_parts.dart';


/// معاينة التقرير الأسبوعي قبل إرساله (FR-50) ثم الإرسال
/// لمنسق HSEQ – الحقل (UC-17 خطوات 5 إلى 8، ومسار 5أ: سبب التأخير).
/// ترجع true إذا أُرسل التقرير.
class WeeklyPreviewScreen extends StatefulWidget {
  final WeeklyReport report;

  const WeeklyPreviewScreen({super.key, required this.report});

  @override
  State<WeeklyPreviewScreen> createState() => _WeeklyPreviewScreenState();
}

class _WeeklyPreviewScreenState extends State<WeeklyPreviewScreen> {
  bool _sending = false;

  WeeklyReport get _r => widget.report;

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// هل رفض الخادم الإرسال لأن سبب التأخير مطلوب؟ (فات الموعد أثناء التعبئة)
  bool _needsLateReason(Object e) {
    if (e is! DioException) return false;
    final data = e.response?.data;
    if (data is! Map) return false;
    final errors = data['errors'];
    return errors is Map && errors.containsKey('late_reason');
  }

  /// التأكيد قبل الإرسال. late = يطلب سبب التأخير (إلزامي).
  /// يرجع null إذا ألغى المستخدم، أو السبب ('' إذا لم يكن متأخرًا).
  Future<String?> _confirm({required bool late}) {
    final pal = Pal.of(context);
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pal.goldBorder),
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('weekly.submit_confirm'),
                  style: TextStyle(color: pal.text, fontSize: 15.5),
                ),
                if (late) ...[
                  const SizedBox(height: 14),
                  Text(
                    tr('weekly.late_reason_hint'),
                    style: TextStyle(
                        color: kErrLine, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  FieldLabel(tr('weekly.late_reason'), required: true),
                  TextFormField(
                    controller: reason,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 2000,
                    style: TextStyle(color: pal.text, fontSize: 14),
                    cursorColor: pal.gold,
                    decoration: fieldDecoration(pal),
                    validator: requiredText,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(foregroundColor: pal.muted),
            child: Text(tr('common.cancel')),
          ),
          TextButton(
            onPressed: () {
              if (late && !formKey.currentState!.validate()) return;
              Navigator.pop(ctx, late ? reason.text.trim() : '');
            },
            style: TextButton.styleFrom(foregroundColor: pal.gold),
            child: Text(
              tr('weekly.submit'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ).whenComplete(() {
      // تُغلق الخانة بعد اختفاء النافذة
      WidgetsBinding.instance.addPostFrameCallback((_) => reason.dispose());
    });
  }

  Future<void> _submit({bool forceLate = false}) async {
    if (_sending) return;
    final late = forceLate || _r.isLate;
    final reason = await _confirm(late: late);
    if (reason == null || !mounted) return; // ألغى

    setState(() => _sending = true);
    try {
      final sent = await WeeklyReports.submit(
        _r.id,
        lateReason: late ? reason : null,
      );
      if (!mounted) return;
      _snack('${tr('weekly.submitted')} ${sent.referenceNo}');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      // فات الموعد بعد فتح المعاينة ← نطلب السبب ونعيد المحاولة
      if (!late && _needsLateReason(e)) {
        await _submit(forceLate: true);
        return;
      }
      _snack(Api.serverMessage(e) ?? tr('weekly.submit_error'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            // الرأس: رجوع + «معاينة التقرير»
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _sending ? null : () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: pal.text, size: 24),
                  ),
                  Expanded(
                    child: Text(
                      tr('weekly.preview_title'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: pal.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  WBanner(
                    color: pal.gold,
                    icon: Icons.fact_check_outlined,
                    text: tr('weekly.preview_hint'),
                  ),
                  ReportInfoCard(report: _r),
                  if (_r.isLate) ...[
                    const SizedBox(height: 10),
                    WBanner(
                      color: kErrLine,
                      icon: Icons.schedule_rounded,
                      text: tr('weekly.late_banner'),
                    ),
                  ],
                  // الأقسام بترتيب نموذج الشركة، للعرض فقط
                  ..._sections(),
                ],
              ),
            ),
            _BottomBar(
              busy: _sending,
              onBack: () => Navigator.of(context).pop(),
              onSubmit: () => _submit(),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections() {
    Widget manual(int no) {
      for (final s in _r.sections) {
        if (s.no == no) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WSectionHeader(no: s.no, title: sectionTitle(_r, s.no), auto: false),
              ManualSectionCard(report: _r, section: s, editable: false),
            ],
          );
        }
      }
      return const SizedBox.shrink();
    }

    return [
      WSectionHeader(no: 1, title: tr('weekly.s1'), auto: true),
      StatisticsCard(auto: _r.auto),
      manual(2),
      WSectionHeader(no: 3, title: tr('weekly.s3'), auto: true),
      AutoBox(child: AutoRows(rows: _r.auto.environment)),
      manual(4),
      manual(5),
      manual(6),
      manual(7),
      WSectionHeader(no: 8, title: tr('weekly.s8'), auto: false),
      EquipmentView(items: _r.equipment),
      WSectionHeader(no: 9, title: tr('weekly.s9'), auto: false),
      ActivitiesView(parts: _r.activityParts, values: _r.activities),
      WSectionHeader(no: 10, title: tr('weekly.s10'), auto: true),
      BriefCard(rows: _r.auto.brief),
    ];
  }
}

/// أسفل الشاشة: «رجوع للتعديل» و«إرسال إلى منسق HSEQ – الحقل»
class _BottomBar extends StatelessWidget {
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback onSubmit;

  const _BottomBar({
    required this.busy,
    required this.onBack,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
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
                onPressed: busy ? null : onBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: pal.text,
                  side: BorderSide(color: pal.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  tr('weekly.back_to_edit'),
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
                onPressed: busy ? null : onSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBronze,
                  foregroundColor: kBronzeInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: busy
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.4, color: kBronzeInk),
                )
                    : Text(
                  tr('weekly.submit'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}