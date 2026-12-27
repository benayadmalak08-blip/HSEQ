import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/appearance.dart';
import '../../core/monthly_reports.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import '../threads/thread_views.dart';
import '../review/review_bar.dart';
import 'new_report_sheet.dart' show monthName;
import 'reports_tab.dart';
import 'weekly_parts.dart';

/// شاشة التقرير الشهري (UC-36): الرأس وثلاثة تبويبات: التقرير | المسار | المحادثة.
/// في «التقرير»: بنود ملف الشركة «Site HSE Monthly Figures» بترتيبها، ولكل سطر مصدره
/// (يدوي، من الأسبوعي، من البلاغات، محسوب)، ثم الملخص والمشاكل وحوادث الشهر.
class MonthlyReportScreen extends StatefulWidget {
  final MonthlyReport report;

  const MonthlyReportScreen({super.key, required this.report});

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
  late MonthlyReport _r = widget.report;
  bool _dirty = false; // تغييرات لم تُحفظ
  bool _busy = false;
  bool _tried = false; // حاول الإرسال ← تظهر الخانات الفارغة بالأحمر
  List<String> _missingReasons = []; // تنبيهات بلا سبب بعد محاولة الإرسال

  // خانة لكل رقم يدوي، ولكل سبب تنبيه، وللنصين
  final Map<String, TextEditingController> _num = {};
  final Map<String, TextEditingController> _reason = {};
  late final TextEditingController _activities =
  TextEditingController(text: _r.activitiesSummary);
  late final TextEditingController _issues =
  TextEditingController(text: _r.pendingIssues);

  @override
  void initState() {
    super.initState();
    for (final s in _r.schema) {
      for (final row in s.rows.where((x) => x.manual)) {
        final k = '${s.key}.${row.key}';
        final v = _r.values[k];
        _num[k] = TextEditingController(text: v == null ? '' : fmtNum(v));
      }
    }
  }

  @override
  void dispose() {
    for (final c in [..._num.values, ..._reason.values]) {
      c.dispose();
    }
    _activities.dispose();
    _issues.dispose();
    super.dispose();
  }

  TextEditingController _reasonCtl(String k) =>
      _reason[k] ??= TextEditingController(text: _r.flagReasons[k] ?? '');

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _changed() {
    if (!_dirty) setState(() => _dirty = true);
  }

  /// ينقل ما في الخانات إلى التقرير قبل الحفظ
  void _collect() {
    _num.forEach((k, c) {
      final t = c.text.trim();
      _r.values[k] = t.isEmpty ? null : num.tryParse(t);
    });
    _reason.forEach((k, c) => _r.flagReasons[k] = c.text.trim());
    _r.activitiesSummary = _activities.text;
    _r.pendingIssues = _issues.text;
  }

  /// حفظ المسودة. يرجع التقرير بعد الحفظ (بالمجاميع والأخطاء والتنبيهات الجديدة)
  Future<bool> _save({bool quiet = false}) async {
    if (_busy) return false;
    _collect();
    setState(() => _busy = true);
    try {
      final saved = await MonthlyReports.save(_r);
      if (!mounted) return true;
      setState(() {
        _r = saved;
        _dirty = false;
      });
      if (!quiet) _snack(tr('weekly.saved'));
      return true;
    } catch (e) {
      if (mounted) _snack(Api.serverMessage(e) ?? tr('weekly.save_error'));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// «تعبئة من الأسبوعي» (FR-60): أنشطة الأسابيع المعتمدة في الملخص
  Future<void> _fillFromWeekly() async {
    try {
      final text = await MonthlyReports.weeklyActivities(_r.id);
      if (!mounted) return;
      if (text.trim().isEmpty) {
        _snack(tr('mo.fill_empty'));
        return;
      }
      if (_activities.text.trim().isNotEmpty &&
          await _ask(tr('mo.fill_replace')) != true) {
        return;
      }
      _activities.text = text;
      _changed();
    } catch (e) {
      if (mounted) _snack(Api.serverMessage(e) ?? tr('reports.load_error'));
    }
  }

  /// الحفظ ← التأكيد (وسبب التأخير) ← الإرسال
  Future<void> _submit({bool forceLate = false}) async {
    setState(() => _tried = true);
    if (!await _save(quiet: true) || !mounted) return;

    // FR-62 وFR-63: نُبيّن الخانات قبل أن نسأل
    final missing = _r.flags.keys
        .where((k) => (_r.flagReasons[k] ?? '').trim().isEmpty)
        .toList();
    if (_r.errors.isNotEmpty || missing.isNotEmpty) {
      setState(() => _missingReasons = missing);
      _snack(_r.errors.isNotEmpty
          ? tr('mo.errors_count').replaceAll('{n}', '${_r.errors.length}')
          : tr('mo.flags_title'));
      return;
    }

    final late = forceLate || _r.isLate;
    final reason = await _confirm(late: late);
    if (reason == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final sent = await MonthlyReports.submit(_r.id,
          lateReason: late ? reason : null);
      if (!mounted) return;
      _snack('${tr('weekly.submitted')} ${sent.referenceNo}');
      Navigator.of(context).pop();
    } on MonthlySubmitError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.lateReasonMissing && !late) {
        await _submit(forceLate: true); // فات الموعد أثناء التعبئة
        return;
      }
      setState(() {
        if (e.errors.isNotEmpty) {
          _r.errors
            ..clear()
            ..addAll(e.errors);
        }
        _missingReasons = e.flags;
      });
      _snack(e.message ?? tr('weekly.submit_error'));
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _snack(Api.serverMessage(e) ?? tr('weekly.submit_error'));
      }
    }
  }

  Future<bool?> _ask(String text) {
    final pal = Pal.of(context);
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pal.goldBorder),
        ),
        content: Text(text, style: TextStyle(color: pal.text, fontSize: 15.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: pal.muted),
            child: Text(tr('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: pal.gold),
            child: Text(tr('common.yes'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  /// تأكيد الإرسال. late = يطلب سبب التأخير. يرجع null إذا ألغى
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
                Text(tr('mo.submit_confirm'),
                    style: TextStyle(color: pal.text, fontSize: 15.5)),
                if (late) ...[
                  const SizedBox(height: 14),
                  Text(tr('weekly.late_reason_hint'),
                      style: const TextStyle(
                          color: kErrLine, fontSize: 13, height: 1.4)),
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
            child: Text(tr('weekly.submit'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) => reason.dispose());
    });
  }

  Future<void> _confirmLeave() async {
    if (await _ask(tr('weekly.unsaved')) == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final st = statusStyle(_r.status, pal);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: pal.bg,
          // منسق HSEQ – الحقل: إرسال للإدارة أو إرجاع، والتقرير في مرحلته (UC-09، UC-12)
          bottomNavigationBar: !(Auth.instance.user?.isSpecialist ?? true) &&
                  _r.stage == 'SiteReview'
              ? ReviewBar(type: 'monthly_report', id: _r.id, referenceNo: _r.referenceNo)
              : null,
          body: SafeArea(
            child: Column(
              children: [
                // ---------- الرأس ----------
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.arrow_back_rounded,
                            color: pal.text, size: 24),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _r.referenceNo,
                              style: TextStyle(
                                color: pal.text,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${tr('status.${_r.status}')} · ${monthName(_r.month)}',
                              style: TextStyle(
                                color: st.color,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                TabBar(
                  labelColor: pal.gold,
                  unselectedLabelColor: pal.muted,
                  indicatorColor: pal.gold,
                  indicatorWeight: 2.5,
                  dividerColor: pal.border,
                  labelStyle:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  unselectedLabelStyle:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  tabs: [
                    Tab(text: tr('weekly.tab_report')),
                    Tab(text: tr('weekly.tab_path')),
                    Tab(text: tr('weekly.tab_chat')),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _reportTab(pal),
                      PathView(type: 'monthly_report', id: _r.id),
                      ChatView(type: 'monthly_report', id: _r.id),
                    ],
                  ),
                ),
                if (_r.editable) _bottomBar(pal),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // تبويب «التقرير»
  // ============================================================

  Widget _reportTab(Pal pal) {
    final pending = _r.pendingWeeks;
    final shownErrors = _r.errors.entries
        .where((e) => _tried || e.value != 'empty')
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        // ---------- التنبيهات ----------
        if ((_r.returnReason ?? '').trim().isNotEmpty && _r.editable)
          WBanner(
            color: kWarn,
            icon: Icons.undo_rounded,
            title: tr('weekly.returned_title'),
            text: '${tr('weekly.returned_reason')}: ${_r.returnReason!.trim()}',
          ),
        if (_r.editable && _r.isLate)
          WBanner(
            color: kErrLine,
            icon: Icons.schedule_rounded,
            text: tr('weekly.late_banner'),
          ),
        if (!_r.editable)
          WBanner(
            color: pal.gold,
            icon: Icons.lock_outline_rounded,
            text: tr('weekly.locked'),
          ),
        if (_r.editable && pending.isNotEmpty)
          WBanner(
            color: kWarn,
            icon: Icons.info_outline_rounded,
            text: tr('mo.weeks_pending').replaceAll('{n}', '${pending.length}'),
          ),
        if (_r.editable && shownErrors > 0)
          WBanner(
            color: kErrLine,
            icon: Icons.error_outline_rounded,
            text: tr('mo.errors_count').replaceAll('{n}', '$shownErrors'),
          ),

        _weeksCard(pal),
        const SizedBox(height: 12),
        _legend(pal),
        const SizedBox(height: 10),

        // ---------- البنود بترتيب ملف الشركة ----------
        for (final s in _r.schema) ...[
          _sectionCard(pal, s),
          const SizedBox(height: 10),
        ],

        // ---------- النصان ----------
        _textSection(
          pal,
          title: tr('mo.s_activities'),
          controller: _activities,
          action: _r.editable
              ? TextButton.icon(
            onPressed: _busy ? null : _fillFromWeekly,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(tr('mo.fill_weekly')),
            style: TextButton.styleFrom(foregroundColor: pal.gold),
          )
              : null,
        ),
        const SizedBox(height: 10),
        _textSection(pal, title: tr('mo.s_issues'), controller: _issues),
        const SizedBox(height: 16),

        // ---------- حوادث الشهر (آلي) ----------
        _title(pal, tr('mo.s_brief')),
        _r.brief.isEmpty
            ? AutoBox(
          child: Text(tr('mo.brief_empty'),
              style: TextStyle(color: pal.muted, fontSize: 13.5)),
        )
            : BriefCard(rows: _r.brief),
      ],
    );
  }

  Widget _title(Pal pal, String text, {Widget? trailing}) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(text,
              style: TextStyle(
                color: pal.text,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              )),
        ),
        if (trailing != null) trailing,
      ],
    ),
  );

  /// أسابيع الشهر وحالة كل تقرير (FR-58)
  Widget _weeksCard(Pal pal) => AutoBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('mo.weeks_title'),
            style: TextStyle(
                color: pal.gold, fontSize: 13, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        for (final w in _r.weeks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${dm(w.periodFrom)} – ${dm(w.periodTo)}'
                        '${w.referenceNo != null ? '  ·  ${w.referenceNo}' : ''}',
                    style: TextStyle(color: pal.text, fontSize: 13),
                  ),
                ),
                Text(
                  w.approved
                      ? tr('mo.week_ok')
                      : w.referenceNo == null
                      ? tr('mo.week_none')
                      : tr('mo.week_pending'),
                  style: TextStyle(
                    color: w.approved ? kOk : kWarn,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  /// شرح شارات المصدر
  Widget _legend(Pal pal) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      for (final s in ['M', 'W', 'R', 'C']) _SourceBadge(source: s),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(tr('mo.auto_note'),
            style: TextStyle(color: pal.muted, fontSize: 12)),
      ),
    ],
  );

  Widget _sectionCard(Pal pal, MSection s) {
    final manual = s.hasManual && _r.editable;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: manual ? pal.surface : AutoBox.bg(pal),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: manual ? pal.goldBorder : pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            lbl('mo.s.${s.key}', s.title),
            style: TextStyle(
                color: pal.gold, fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          for (final row in s.rows) _row(pal, s, row),
          if (s.key == 'ltifr')
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(tr('mo.ltifr_note'),
                  style: TextStyle(color: pal.muted, fontSize: 11.5, height: 1.4)),
            ),
        ],
      ),
    );
  }

  Widget _row(Pal pal, MSection s, MRow row) {
    final k = '${s.key}.${row.key}';
    final err = _r.errors[k];
    final showErr = err != null && (_tried || err != 'empty');
    final flag = _r.flags[k];
    final needReason = _missingReasons.contains(k);
    final editable = row.manual && _r.editable;
    final total = row.key == 'total' || row.source == 'C';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lbl('mo.r.$k', row.label),
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 13.5,
                    fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              _SourceBadge(source: row.source, compact: true),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: editable
                    ? TextField(
                  controller: _num[k],
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.numberWithOptions(
                      decimal: !row.integer),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(row.integer ? r'^\d*' : r'^\d*\.?\d*')),
                  ],
                  onChanged: (_) => _changed(),
                  style: TextStyle(
                      color: pal.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700),
                  cursorColor: pal.gold,
                  decoration: fieldDecoration(pal,
                      error: showErr ? '' : null)
                      .copyWith(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 10),
                    errorStyle: const TextStyle(height: 0, fontSize: 0),
                  ),
                )
                    : Text(
                  fmtNum(_r.values[k]),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          // FR-62: سبب رفض الرقم
          if (showErr)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4, start: 2),
              child: Text(tr('mo.err.$err'),
                  style: const TextStyle(color: kErrLine, fontSize: 12)),
            ),
          // FR-63: رقم لافت ← سبب مكتوب
          if (flag != null) ...[
            const SizedBox(height: 6),
            Text(tr('mo.flag.$flag'),
                style: const TextStyle(
                    color: kWarn, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            TextField(
              controller: _reasonCtl(k),
              enabled: _r.editable,
              minLines: 1,
              maxLines: 3,
              maxLength: 2000,
              onChanged: (_) => _changed(),
              style: TextStyle(color: pal.text, fontSize: 13.5),
              cursorColor: pal.gold,
              decoration: fieldDecoration(pal,
                  error: needReason ? tr('common.required') : null)
                  .copyWith(
                hintText: tr('mo.flag_reason'),
                isDense: true,
                counterText: '',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _textSection(Pal pal,
      {required String title,
        required TextEditingController controller,
        Widget? action}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(pal, title, trailing: action),
        TextField(
          controller: controller,
          enabled: _r.editable,
          minLines: 4,
          maxLines: 12,
          maxLength: 50000,
          onChanged: (_) => _changed(),
          style: TextStyle(color: pal.text, fontSize: 14, height: 1.5),
          cursorColor: pal.gold,
          decoration: fieldDecoration(pal).copyWith(
            hintText: tr('weekly.activities_hint'),
            counterText: '',
          ),
        ),
      ],
    );
  }

  /// أسفل الشاشة: «حفظ مسودة» و«إرسال»
  Widget _bottomBar(Pal pal) => Container(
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
              onPressed: _busy ? null : () => _save(),
              style: OutlinedButton.styleFrom(
                foregroundColor: pal.text,
                side: BorderSide(color: pal.border),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: _busy
                  ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.2, color: pal.gold),
              )
                  : Text(tr('weekly.save'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _busy ? null : () => _submit(),
              style: ElevatedButton.styleFrom(
                backgroundColor: kBronze,
                foregroundColor: kBronzeInk,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(tr('report.send'),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ],
    ),
  );
}

/// شارة المصدر: يدوي (ذهبي)، من الأسبوعي، من البلاغات، محسوب (رمادي)
class _SourceBadge extends StatelessWidget {
  final String source;
  final bool compact;

  const _SourceBadge({required this.source, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final color = switch (source) {
      'M' => pal.gold,
      'W' => const Color(0xFF5B9BD5),
      'R' => kWarn,
      _ => pal.muted,
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 9, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        compact ? source : tr('mo.src.$source'),
        style: TextStyle(
          color: color,
          fontSize: compact ? 10.5 : 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}