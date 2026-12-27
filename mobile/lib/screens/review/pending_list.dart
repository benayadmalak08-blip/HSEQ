import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/monthly_reports.dart';
import '../../core/review.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../cases/case_detail_screen.dart';
import '../report/risk_matrix.dart' show riskColor;
import '../report/type_sheet.dart' show caseTypeIcon;
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';

/// يفتح البلاغ أو التقرير للمراجعة (UC-09 خطوة 1 → UC-40)، ويحدّث القائمة بعد الرجوع
Future<void> openReviewItem(BuildContext context, PendingItem item) async {
  try {
    final Widget page = switch (item.type) {
      'weekly_report' =>
        WeeklyReportScreen(report: await WeeklyReports.get(item.id)),
      'monthly_report' =>
        MonthlyReportScreen(report: await MonthlyReports.get(item.id)),
      _ => CaseDetailScreen(id: item.id, referenceNo: item.referenceNo),
    };
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    ReviewInbox.instance.refresh();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(Api.serverMessage(e) ?? tr('rev.open_failed'))));
  }
}

/// سطر عنصر بانتظار المراجعة
class PendingTile extends StatelessWidget {
  final PendingItem item;

  const PendingTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final isCase = item.type == 'case';
    final accent = isCase && item.riskLevel != null
        ? riskColor(item.riskLevel!)
        : kBronze;
    final icon = isCase
        ? caseTypeIcon(item.caseType ?? '')
        : Icons.description_outlined;
    final when = item.arrivedAt == null
        ? ''
        : DateFormat('dd/MM/yyyy HH:mm').format(item.arrivedAt!.toLocal());

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openReviewItem(context, item),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: item.fromHq
                  ? const Color(0xFFE8893A).withValues(alpha: 0.6)
                  : item.isLate
                      ? kErrLine.withValues(alpha: 0.6)
                      : pal.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.14),
              ),
              child: Icon(icon, color: accent, size: 21),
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
                          item.referenceNo,
                          style: TextStyle(
                              color: pal.text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (item.isLate)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: kErrLine.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(tr('rev.late'),
                              style: const TextStyle(
                                  color: kErrLine,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${tr('rev.kind.${item.type}')} · ${item.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: pal.text, fontSize: 12.5),
                  ),
                  if (when.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text('${tr('rev.arrived')}: $when',
                        style: TextStyle(color: pal.muted, fontSize: 11.5)),
                  ],
                  // أرجعته الإدارة: السبب ظاهر
                  if (item.fromHq) ...[
                    const SizedBox(height: 4),
                    Text('${tr('ret.reason')}: ${item.returnReason}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFFE8893A), fontSize: 12)),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: pal.muted, size: 20),
          ],
        ),
      ),
    );
  }
}

/// «بانتظار مراجعتي» كاملة
class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key});

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  final store = ReviewInbox.instance;

  @override
  void initState() {
    super.initState();
    store.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: pal.text, size: 24),
                  ),
                  Text(
                    tr('rev.pending'),
                    style: TextStyle(
                        color: pal.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: store,
                builder: (context, _) => RefreshIndicator(
                  color: pal.gold,
                  onRefresh: store.refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    children: [
                      if (store.loading && !store.loaded)
                        Padding(
                          padding: const EdgeInsets.only(top: 60),
                          child: Center(
                              child:
                                  CircularProgressIndicator(color: pal.gold)),
                        )
                      else if (store.error != null && store.items.isEmpty)
                        PendingEmpty(text: tr('rev.load_failed'))
                      else if (store.items.isEmpty)
                        PendingEmpty(text: tr('rev.empty'))
                      else
                        for (final item in store.items) ...[
                          PendingTile(item: item),
                          const SizedBox(height: 10),
                        ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PendingEmpty extends StatelessWidget {
  final String text;

  const PendingEmpty({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Icon(Icons.fact_check_outlined, color: pal.muted, size: 42),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 13.5)),
        ],
      ),
    );
  }
}