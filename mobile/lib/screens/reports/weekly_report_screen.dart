import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import 'reports_tab.dart';
import 'weekly_parts.dart';
import 'weekly_preview_screen.dart';
import 'weekly_section_screen.dart';
import '../threads/thread_views.dart';
import '../review/review_bar.dart';

/// شاشة التقرير الأسبوعي كما في النموذج الأولي (الشكل 3.3-11):
/// الرأس (الرقم المرجعي + المرحلة) وثلاثة تبويبات: التقرير | المسار | المحادثة.
/// في «التقرير» تظهر الأقسام العشرة بطاقاتٍ بترتيب نموذج الشركة، وكل قسم يُفتح بنفسه.
class WeeklyReportScreen extends StatefulWidget {
  final WeeklyReport report;

  const WeeklyReportScreen({super.key, required this.report});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  late WeeklyReport _r = widget.report;
  bool _dirty = false; // تغييرات لم تُحفظ
  bool _saving = false;

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// يفتح قسمًا (للتعبئة أو للاطلاع)
  Future<void> _openSection(int no) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => WeeklySectionScreen(report: _r, no: no),
      ),
    );
    if (!mounted) return;
    setState(() {
      if (changed == true) _dirty = true;
    });
  }

  /// حفظ المسودة في الخادم. quiet = بدون رسالة «تم الحفظ»
  Future<bool> _save({bool quiet = false}) async {
    if (_saving) return false;
    if (_r.equipment.any((e) => !e.isComplete)) {
      _snack(tr('weekly.eq_incomplete'));
      return false;
    }
    setState(() => _saving = true);
    try {
      final saved = await WeeklyReports.save(_r);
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
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _preview() async {
    // FR-49: قسم أنشطة HSEQ لا يكون فارغًا
    if (_r.activitiesEmpty) {
      _snack(tr('weekly.activities_required'));
      return;
    }
    if (!await _save(quiet: true)) return;
    if (!mounted) return;
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => WeeklyPreviewScreen(report: _r)),
    );
    // أُرسل ← نرجع للقائمة
    if (sent == true && mounted) Navigator.of(context).pop();
  }

  /// خروج وفيه تغييرات لم تُحفظ ← تأكيد
  Future<void> _confirmLeave() async {
    final pal = Pal.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pal.goldBorder),
        ),
        content: Text(
          tr('weekly.unsaved'),
          style: TextStyle(color: pal.text, fontSize: 15.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: pal.muted),
            child: Text(tr('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: kErrLine),
            child: Text(
              tr('weekly.leave'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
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
              ? ReviewBar(type: 'weekly_report', id: _r.id, referenceNo: _r.referenceNo)
              : null,
          body: SafeArea(
            child: Column(
              children: [
                // ---------- الرأس: الرقم المرجعي + المرحلة ----------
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
                              '${tr('status.${_r.status}')} · '
                                  '${dm(_r.periodFrom)} – ${dmy(_r.periodTo)}',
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
                // ---------- التبويبات ----------
                TabBar(
                  labelColor: pal.gold,
                  unselectedLabelColor: pal.muted,
                  indicatorColor: pal.gold,
                  indicatorWeight: 2.5,
                  dividerColor: pal.border,
                  labelStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800),
                  unselectedLabelStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600),
                  tabs: [
                    Tab(text: tr('weekly.tab_report')),
                    Tab(text: tr('weekly.tab_path')),
                    Tab(text: tr('weekly.tab_chat')),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _ReportTab(report: _r, onOpen: _openSection),
                      // المسار والمحادثة: الخطوة القادمة (للتقرير والبلاغ)
                                            PathView(type: 'weekly_report', id: _r.id),
                      ChatView(type: 'weekly_report', id: _r.id),],
                  ),
                ),
                if (_r.editable)
                  _BottomBar(
                    busy: _saving,
                    onSave: () => _save(),
                    onPreview: _preview,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// تبويب «التقرير»: التنبيهات + بطاقات الأقسام العشرة
// ============================================================

class _ReportTab extends StatelessWidget {
  final WeeklyReport report;
  final ValueChanged<int> onOpen;

  const _ReportTab({required this.report, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final r = report;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        // ---------- التنبيهات ----------
        if (r.isReturned)
          WBanner(
            color: kWarn,
            icon: Icons.undo_rounded,
            title: tr('weekly.returned_title'),
            text: '${tr('weekly.returned_reason')}: ${r.returnReason!.trim()}',
          ),
        if (r.editable && r.isLate)
          WBanner(
            color: kErrLine,
            icon: Icons.schedule_rounded,
            text: tr('weekly.late_banner'),
          ),
        if (!r.editable)
          WBanner(
            color: pal.gold,
            icon: Icons.lock_outline_rounded,
            text: tr('weekly.locked'),
          ),
        ReportInfoCard(report: r),
        const SizedBox(height: 8),
        // ---------- الأقسام بترتيب نموذج الشركة ----------
        for (final no in sectionOrder) ...[
          SectionTile(report: r, no: no, onTap: () => onOpen(no)),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// ترتيب الأقسام في نموذج الشركة
const sectionOrder = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

/// الأقسام الآلية (رمادي): تُحسب من البلاغات ولا تُعدَّل
const autoSections = {1, 3, 10};

/// بطاقة قسم: الرقم، الاسم، ملخص ما فيه، وحالته
class SectionTile extends StatelessWidget {
  final WeeklyReport report;
  final int no;
  final VoidCallback onTap;

  const SectionTile({
    super.key,
    required this.report,
    required this.no,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final auto = autoSections.contains(no);
    final s = sectionSummary(report, no);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: auto ? AutoBox.bg(pal) : pal.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: s.missing
                  ? kErrLine.withValues(alpha: 0.5)
                  : (auto ? pal.border : pal.goldBorder),
            ),
          ),
          child: Row(
            children: [
              // رقم القسم
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: auto
                      ? pal.muted.withValues(alpha: 0.16)
                      : kBronze.withValues(alpha: 0.14),
                ),
                child: Text(
                  '$no',
                  style: TextStyle(
                    color: auto ? pal.muted : pal.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sectionTitle(report, no),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: pal.text,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      s.text,
                      style: TextStyle(
                        color: s.missing ? kErrLine : pal.muted,
                        fontSize: 12.5,
                        fontWeight:
                        s.missing ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // آلي = قفل، فيه بيانات = صح، فارغ = دائرة
              Icon(
                auto
                    ? Icons.lock_outline_rounded
                    : s.filled
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: auto
                    ? pal.muted
                    : s.filled
                    ? kOk
                    : (s.missing ? kErrLine : pal.muted),
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  final IconData icon;

  const _Soon({required this.icon});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: pal.gold, size: 36),
          const SizedBox(height: 10),
          Text(tr('common.soon'),
              style: TextStyle(color: pal.muted, fontSize: 14)),
        ],
      ),
    );
  }
}

/// أسفل الشاشة: «حفظ مسودة» و«معاينة وإرسال»
class _BottomBar extends StatelessWidget {
  final bool busy;
  final VoidCallback onSave;
  final VoidCallback onPreview;

  const _BottomBar({
    required this.busy,
    required this.onSave,
    required this.onPreview,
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
                onPressed: busy ? null : onSave,
                style: OutlinedButton.styleFrom(
                  foregroundColor: pal.text,
                  side: BorderSide(color: pal.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: busy
                    ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: pal.gold),
                )
                    : Text(
                  tr('weekly.save'),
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
                onPressed: busy ? null : onPreview,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBronze,
                  foregroundColor: kBronzeInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  tr('weekly.preview'),
                  style: const TextStyle(
                    fontSize: 15,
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