import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/monthly_reports.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';

/// المنسق: التقارير الأسبوعية والشهرية لحقله وحالة كل منها (FR-26)
/// ما لم يُرسَل بعد يظهر بحالته فقط، ولا يُفتح محتواه قبل إرساله.
class SiteReportsTab extends StatefulWidget {
  const SiteReportsTab({super.key});

  @override
  State<SiteReportsTab> createState() => _SiteReportsTabState();
}

/// سطر موحّد للأسبوعي والشهري
class _Row {
  final String kind; // weekly / monthly
  final int id;
  final String referenceNo;
  final String period;
  final String dueDate;
  final String stage;
  final String status; // draft | late | returned | sent
  final String? returnReason;

  const _Row(this.kind, this.id, this.referenceNo, this.period, this.dueDate,
      this.stage, this.status, this.returnReason);

  /// يُفتح ما أُرسل أو أُرجع فقط
  bool get canOpen => status == 'sent' || status == 'returned';
}

class _SiteReportsTabState extends State<SiteReportsTab> {
  bool _monthly = false;
  List<_Row> _weekly = [];
  List<_Row> _monthlyRows = [];
  bool _loading = true;
  Object? _error;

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
      final w = await WeeklyReports.list();
      final m = await MonthlyReports.list();
      if (!mounted) return;
      setState(() {
        _weekly = [
          for (final r in w.items)
            _Row('weekly', r.id, r.referenceNo,
                '${tr('site.week')} ${r.weekNo} · ${r.periodFrom} → ${r.periodTo}',
                r.dueDate, r.stage, r.status, r.returnReason),
        ];
        _monthlyRows = [
          for (final r in m.items)
            _Row('monthly', r.id, r.referenceNo, r.month, r.dueDate, r.stage,
                r.status, r.returnReason),
        ];
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(_Row r) async {
    if (!r.canOpen) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('site.not_sent'))));
      return;
    }
    try {
      final Widget page = r.kind == 'weekly'
          ? WeeklyReportScreen(report: await WeeklyReports.get(r.id))
          : MonthlyReportScreen(report: await MonthlyReports.get(r.id));
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(Api.serverMessage(e) ?? tr('rev.open_failed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;
    final rows = _monthly ? _monthlyRows : _weekly;

    Widget seg(String label, bool on, VoidCallback onTap) => Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? pal.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: on ? Border.all(color: pal.goldBorder) : null,
              ),
              child: Text(label,
                  style: TextStyle(
                      color: on ? pal.gold : pal.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
        );

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(tr('nav.reports')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: pal.dark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF1F2F4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  seg('${tr('rev.kind.weekly_report')} (${_weekly.length})',
                      !_monthly, () => setState(() => _monthly = false)),
                  seg('${tr('rev.kind.monthly_report')} (${_monthlyRows.length})',
                      _monthly, () => setState(() => _monthly = true)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              color: pal.gold,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(18, 4, 18, 110 + bottom),
                children: [
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.only(top: 80),
                      child: Center(
                          child: CircularProgressIndicator(color: pal.gold)),
                    )
                  else if (_error != null)
                    _Info(text: tr('site.reports_failed'))
                  else if (rows.isEmpty)
                    _Info(text: tr('site.reports_empty'))
                  else
                    for (final r in rows) ...[
                      _ReportTile(row: r, onTap: () => _open(r)),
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

class _ReportTile extends StatelessWidget {
  final _Row row;
  final VoidCallback onTap;

  const _ReportTile({required this.row, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    // لم يُرسَل: حالته من الأخصائي (مسودة أو متأخر). غير ذلك: مرحلته في المسار
    final (String label, Color color) = switch (row.status) {
      'draft' => (tr('site.rs.draft'), const Color(0xFF8A8E98)),
      'late' => (tr('site.rs.late'), kErrLine),
      'returned' => (tr('ret.badge'), const Color(0xFFE8893A)),
      _ => (
          tr('stage.${row.stage}'),
          row.stage == 'Closed'
              ? const Color(0xFF34C17B)
              : row.stage == 'SiteReview'
                  ? kBronze
                  : const Color(0xFF4F7BFF),
        ),
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: pal.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(row.referenceNo,
                      style: TextStyle(
                          color: pal.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(label,
                      style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(row.period, style: TextStyle(color: pal.text, fontSize: 12.5)),
            const SizedBox(height: 3),
            Text('${tr('site.due')}: ${row.dueDate}',
                style: TextStyle(color: pal.muted, fontSize: 12)),
            if (row.status == 'returned' && row.returnReason != null) ...[
              const SizedBox(height: 6),
              Text('${tr('ret.reason')}: ${row.returnReason}',
                  style: const TextStyle(
                      color: Color(0xFFE8893A), fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  final String text;

  const _Info({required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(Icons.description_outlined, color: pal.muted, size: 42),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 14)),
        ],
      ),
    );
  }
}