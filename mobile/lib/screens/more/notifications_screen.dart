import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/monthly_reports.dart';
import '../../core/notifications.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../cases/case_detail_screen.dart';
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';
import '../quality/audit_detail_screen.dart';
import '../quality/ncr_detail_screen.dart';

/// الإشعارات (UC-28، FR-82): مصنفة عاجل/مُرجَع/جديد، والضغط يفتح العنصر
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final store = Notifications.instance;
  String? _filter; // null = الكل
  bool _showDone = false; // false = يحتاج تصرفك، true = تمت

  static const _cats = ['Urgent', 'Returned', 'New'];

  @override
  void initState() {
    super.initState();
    // UC-28: تُعرض ثم تُعلَّم مقروءة (FR-85: يتحدّث رقم الجرس)
    store.refresh().then((_) => store.markSeen());
  }

  Color _color(String cat) => switch (cat) {
    'Urgent' => kErrLine,
    'Returned' => const Color(0xFFE8893A),
    _ => kBronze,
  };

  IconData _icon(String cat) => switch (cat) {
    'Urgent' => Icons.priority_high_rounded,
    'Returned' => Icons.undo_rounded,
    _ => Icons.fiber_new_rounded,
  };

  Future<void> _open(AppNotification n) async {
    store.markRead(n);
    // بعد الرجوع من العنصر: يتحدّث «يحتاج تصرفك / تمت»
    Future<void> back() => store.refresh();
    final id = n.subjectId;
    if (id == null) return;
    try {
      Widget? page;
      switch (n.subjectType) {
        case 'case':
          page = CaseDetailScreen(id: id, referenceNo: n.referenceNo ?? '—');
        case 'weekly_report':
          page = WeeklyReportScreen(report: await WeeklyReports.get(id));
        case 'monthly_report':
          page = MonthlyReportScreen(report: await MonthlyReports.get(id));
        case 'audit':
          page = AuditDetailScreen(id: id, referenceNo: n.referenceNo ?? '—');
        case 'nonconformity':
          page = NcrDetailScreen(id: id, referenceNo: n.referenceNo ?? '—');
      }
      if (page == null || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
      back();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(Api.serverMessage(e) ?? tr('notif.open_failed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final list = store.items
                .where((n) => n.isDone == _showDone)
                .where((n) => _filter == null || n.category == _filter)
                .toList();

            return Column(
              children: [
                // الرأس: رجوع + العنوان + تعليم الكل
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.arrow_back_rounded,
                            color: pal.text, size: 24),
                      ),
                      Expanded(
                        child: Text(
                          tr('nav.notif'),
                          style: TextStyle(
                              color: pal.text,
                              fontSize: 19,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),

                // يحتاج تصرفك / تمت
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(
                    children: [
                      for (final done in [false, true]) ...[
                        Expanded(
                          child: ChoiceChip(
                            label: SizedBox(
                              width: double.infinity,
                              child: Text(
                                done
                                    ? '${tr('notif.done')} (${store.done})'
                                    : '${tr('notif.pending')} (${store.unread})',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            selected: _showDone == done,
                            onSelected: (_) => setState(() => _showDone = done),
                            showCheckmark: false,
                            selectedColor: (done
                                    ? const Color(0xFF34C17B)
                                    : const Color(0xFFE8893A))
                                .withValues(alpha: 0.22),
                            labelStyle: TextStyle(
                                color: pal.text, fontWeight: FontWeight.w700),
                            side: BorderSide(color: pal.border),
                            backgroundColor: pal.surface,
                          ),
                        ),
                        if (!done) const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),

                // الفلاتر: الكل / عاجل / مُرجَع / جديد
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final c in [null, ..._cats]) ...[
                        ChoiceChip(
                          label: Text(c == null
                              ? tr('notif.all')
                              : tr('notif.cat.$c')),
                          selected: _filter == c,
                          onSelected: (_) => setState(() => _filter = c),
                          selectedColor: kBronze.withValues(alpha: 0.25),
                          labelStyle: TextStyle(color: pal.text),
                          side: BorderSide(color: pal.border),
                          backgroundColor: pal.surface,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),

                Expanded(
                  child: RefreshIndicator(
                    color: pal.gold,
                    onRefresh: store.refresh,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (s) {
                        if (s.metrics.extentAfter < 200) store.loadMore();
                        return false;
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                        children: [
                          if (!store.loaded && store.loading)
                            Padding(
                              padding: const EdgeInsets.only(top: 60),
                              child: Center(
                                  child: CircularProgressIndicator(
                                      color: pal.gold)),
                            )
                          else if (store.error != null && store.items.isEmpty)
                            _Empty(text: tr('notif.load_failed'))
                          else if (list.isEmpty)
                              _Empty(
                                  text: _showDone
                                      ? tr('notif.none_done')
                                      : tr('notif.none_pending'))
                            else
                              for (final n in list) ...[
                                _Tile(
                                  n: n,
                                  color: _color(n.category),
                                  icon: _icon(n.category),
                                  onTap: () => _open(n),
                                ),
                                const SizedBox(height: 10),
                              ],
                          if (store.loaded && store.loading)
                            Center(
                                child: CircularProgressIndicator(
                                    color: pal.gold)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final AppNotification n;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _Tile({
    required this.n,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    // تم: رمادي وعليه ✓
    final color = n.isDone ? const Color(0xFF34C17B) : this.color;
    final icon = n.isDone ? Icons.check_circle_outline_rounded : this.icon;
    final time = n.createdAt == null
        ? ''
        : DateFormat('dd/MM/yyyy  HH:mm').format(n.createdAt!);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: n.isRead ? pal.border : color.withValues(alpha: 0.6)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.14),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        n.isDone
                            ? '${tr('notif.cat.${n.category}')} · ${tr('notif.done_tag')}'
                            : tr('notif.cat.${n.category}'),
                        style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      Text(time,
                          style: TextStyle(color: pal.muted, fontSize: 11.5)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    n.text,
                    style: TextStyle(
                      color: n.isDone ? pal.muted : pal.text,
                      fontSize: 13.5,
                      fontWeight: n.isRead ? FontWeight.w400 : FontWeight.w700,
                      decoration: n.isDone ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ],
              ),
            ),
            if (!n.isRead) ...[
              const SizedBox(width: 8),
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(top: 4),
                decoration:
                BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;

  const _Empty({required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          Icon(Icons.notifications_off_outlined, color: pal.muted, size: 44),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 14)),
        ],
      ),
    );
  }
}