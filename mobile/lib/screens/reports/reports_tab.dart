import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/monthly_reports.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import 'monthly_report_screen.dart';
import 'new_report_sheet.dart';
import 'weekly_report_screen.dart';

/// تبويب «التقارير» لأخصائي التقارير – الحقل:
/// أسبوعية | شهرية، وفلاتر حسب الحالة، وزر «تقرير جديد».
class ReportsTab extends StatefulWidget {
  const ReportsTab({super.key});

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  bool _monthly = false; // أسبوعية / شهرية
  String _filter = 'all'; // all | draft | late | returned | sent

  WeeklyList? _data;
  MonthlyList? _mData;
  bool _loading = true;
  String? _error;
  int? _opening; // التقرير الذي يُفتح الآن

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // القائمتان معًا: التبديل بين التبويبين بدون انتظار
      final r = await Future.wait([WeeklyReports.list(), MonthlyReports.list()]);
      if (mounted) {
        setState(() {
          _data = r[0] as WeeklyList;
          _mData = r[1] as MonthlyList;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = Api.serverMessage(e) ?? tr('reports.load_error'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// يفتح تقريرًا برقمه (أسبوعي أو شهري حسب التبويب)، ثم يحدّث القائمة بعد الرجوع
  Future<void> _open(int id) async {
    if (_opening != null) return;
    setState(() => _opening = id);
    try {
      if (_monthly) {
        final report = await MonthlyReports.get(id);
        if (!mounted) return;
        await _pushMonthly(report);
      } else {
        final report = await WeeklyReports.get(id);
        if (!mounted) return;
        await _push(report);
      }
    } catch (e) {
      if (mounted) _snack(Api.serverMessage(e) ?? tr('reports.open_error'));
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  Future<void> _push(WeeklyReport report) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WeeklyReportScreen(report: report)),
    );
    if (mounted) await _load();
  }

  Future<void> _pushMonthly(MonthlyReport report) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MonthlyReportScreen(report: report)),
    );
    if (mounted) await _load();
  }

  /// «تقرير جديد»: النوع من التبويب المفتوح
  Future<void> _new() async {
    final result = await showNewReportSheet(context, monthly: _monthly);
    if (!mounted || result == null) return;
    if (result.weekly != null) {
      await _push(result.weekly!);
    } else if (result.monthly != null) {
      await _pushMonthly(result.monthly!);
    } else if (result.existingId != null) {
      await _open(result.existingId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    // سطور القائمة المعروضة (أسبوعية أو شهرية)
    final counts = _monthly ? _mData?.counts : _data?.counts;
    final List<({int id, String status, WeeklyItem? weekly, MonthlyItem? monthly})> all =
    _monthly
        ? [
      for (final i in _mData?.items ?? const <MonthlyItem>[])
        (id: i.id, status: i.status, weekly: null, monthly: i),
    ]
        : [
      for (final i in _data?.items ?? const <WeeklyItem>[])
        (id: i.id, status: i.status, weekly: i, monthly: null),
    ];
    final items = all.where((i) => _filter == 'all' || i.status == _filter).toList();
    final loaded = _monthly ? _mData != null : _data != null;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(tr('nav.reports')),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Column(
              children: [
                _Segment(
                  monthly: _monthly,
                  onChanged: (m) => setState(() {
                    _monthly = m;
                    _filter = 'all';
                  }),
                ),
                const SizedBox(height: 12),
                _NewButton(onTap: _new),
              ],
            ),
          ),
          if (counts != null)
            _Filters(
              selected: _filter,
              counts: counts,
              onChanged: (f) => setState(() => _filter = f),
            ),
          Expanded(
            child: RefreshIndicator(
              color: pal.gold,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(18, 8, 18, 110 + bottom),
                children: [
                  if (_loading && !loaded)
                    Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: Center(
                        child: CircularProgressIndicator(color: pal.gold),
                      ),
                    )
                  else if (_error != null && !loaded) ...[
                    ErrorBox(_error!),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(tr('common.retry')),
                        style: TextButton.styleFrom(foregroundColor: pal.gold),
                      ),
                    ),
                  ] else if (all.isEmpty)
                    _Empty(
                      icon: _monthly
                          ? Icons.calendar_month_outlined
                          : Icons.description_outlined,
                      title: tr(_monthly ? 'reports.empty_monthly' : 'reports.empty'),
                      hint: tr(_monthly
                          ? 'reports.empty_monthly_hint'
                          : 'reports.empty_hint'),
                    )
                  else if (items.isEmpty)
                      _Empty(
                        icon: Icons.filter_alt_off_outlined,
                        title: tr('reports.empty_filter'),
                      )
                    else
                      for (final i in items) ...[
                        i.monthly != null
                            ? ReportCard.monthly(
                          item: i.monthly!,
                          busy: _opening == i.id,
                          onTap: () => _open(i.id),
                        )
                            : ReportCard(
                          item: i.weekly!,
                          busy: _opening == i.id,
                          onTap: () => _open(i.id),
                        ),
                        const SizedBox(height: 10),
                      ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// قطع مشتركة
// ============================================================

/// «2026-12-20» ← «20/12/2026»
String dmy(String ymd) {
  final p = ymd.split('T').first.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : ymd;
}

/// «2026-12-20» ← «20/12»
String dm(String ymd) {
  final p = ymd.split('T').first.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}' : ymd;
}

/// لون «مُرجع» (برتقالي): غير ألوان مستويات الخطورة حتى لا تختلط
const kWarn = Color(0xFFE8893A);

/// لون «مُرسل» (أخضر هادئ)
const kOk = Color(0xFF4CAF7A);

/// لون كل حالة وأيقونتها
({Color color, IconData icon}) statusStyle(String status, Pal pal) =>
    switch (status) {
      'late' => (color: kErrLine, icon: Icons.schedule_rounded),
      'returned' => (color: kWarn, icon: Icons.undo_rounded),
      'sent' => (color: kOk, icon: Icons.send_rounded),
      _ => (color: pal.gold, icon: Icons.edit_note_rounded),
    };

/// بطاقة تقرير في القائمة (أسبوعي أو شهري)
class ReportCard extends StatelessWidget {
  final String badge; // W52 أو M11
  final String referenceNo;
  final String period; // «20/12 – 26/12/2026» أو «نوفمبر 2026»
  final String status;
  final String stage;
  final String dueDate;
  final String? returnReason;
  final bool busy;
  final VoidCallback onTap;

  ReportCard({
    super.key,
    required WeeklyItem item,
    required this.busy,
    required this.onTap,
  })  : badge = 'W${item.weekNo.toString().padLeft(2, '0')}',
        referenceNo = item.referenceNo,
        period = '${dm(item.periodFrom)} – ${dmy(item.periodTo)}',
        status = item.status,
        stage = item.stage,
        dueDate = item.dueDate,
        returnReason = item.returnReason;

  ReportCard.monthly({
    super.key,
    required MonthlyItem item,
    required this.busy,
    required this.onTap,
  })  : badge = 'M${item.month.split('-').last}',
        referenceNo = item.referenceNo,
        period = monthName(item.month),
        status = item.status,
        stage = item.stage,
        dueDate = item.dueDate,
        returnReason = item.returnReason;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final st = statusStyle(status, pal);

    // السطر الثاني: سبب الإرجاع، أو المرحلة للمُرسل، أو الموعد للمسودة
    final sub = switch (status) {
      'returned' => '${tr('weekly.returned_reason')}: ${returnReason ?? ''}',
      'sent' => tr('stage.$stage'),
      _ => '${tr('reports.due')}: ${dmy(dueDate)}',
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: pal.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: status == 'draft' || status == 'sent'
                  ? pal.border
                  : st.color.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              // رقم الأسبوع أو الشهر داخل دائرة
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: st.color.withValues(alpha: 0.12),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: st.color,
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            referenceNo,
                            style: TextStyle(
                              color: pal.text,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        _StatusChip(status: status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(period, style: TextStyle(color: pal.text, fontSize: 13)),
                    const SizedBox(height: 3),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pal.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              busy
                  ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.2, color: pal.gold),
              )
              // السهم ينقلب وحده في العربي (اتجاه النص)
                  : Icon(Icons.chevron_right_rounded, color: pal.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final st = statusStyle(status, pal);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: st.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(st.icon, color: st.color, size: 13),
          const SizedBox(width: 4),
          Text(
            tr('status.$status'),
            style: TextStyle(
              color: st.color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// أسبوعية | شهرية
class _Segment extends StatelessWidget {
  final bool monthly;
  final ValueChanged<bool> onChanged;

  const _Segment({required this.monthly, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    Widget item(bool m, String label) {
      final on = monthly == m;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(m),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? kBronze.withValues(alpha: 0.16) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? pal.goldBorder : Colors.transparent),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: on ? pal.gold : pal.muted,
                fontSize: 14,
                fontWeight: on ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          item(false, tr('reports.tab_weekly')),
          const SizedBox(width: 4),
          item(true, tr('reports.tab_monthly')),
        ],
      ),
    );
  }
}

/// زر «تقرير جديد»
class _NewButton extends StatelessWidget {
  final VoidCallback onTap;

  const _NewButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.add_rounded, size: 22),
        label: Text(
          tr('reports.new'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: kBronze,
          foregroundColor: kBronzeInk,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}

/// الفلاتر: الكل، مسودات، متأخرة، مُرجعة، مُرسلة (مع العدد)
class _Filters extends StatelessWidget {
  final String selected;
  final Map<String, int> counts;
  final ValueChanged<String> onChanged;

  const _Filters({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  static const _keys = ['all', 'draft', 'late', 'returned', 'sent'];

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: _keys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final k = _keys[i];
          final on = selected == k;
          final color = k == 'all' ? pal.gold : statusStyle(k, pal).color;
          return GestureDetector(
            onTap: () => onChanged(k),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? color.withValues(alpha: 0.16) : pal.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: on ? color.withValues(alpha: 0.6) : pal.border,
                ),
              ),
              child: Text(
                '${tr('reports.f_$k')}  ${counts[k] ?? 0}',
                style: TextStyle(
                  color: on ? color : pal.text,
                  fontSize: 13,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// رسالة «لا يوجد»
class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;

  const _Empty({required this.icon, required this.title, this.hint});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 50, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kBronze.withValues(alpha: 0.08),
              border: Border.all(color: pal.goldBorder),
            ),
            child: Icon(icon, color: pal.gold, size: 32),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: pal.text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 13, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}