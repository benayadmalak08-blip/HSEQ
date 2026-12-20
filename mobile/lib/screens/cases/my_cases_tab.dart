import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/appearance.dart';
import '../../core/drafts.dart';
import '../../core/my_cases.dart';
import '../../core/sync.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../report/new_case_screen.dart';
import '../report/type_sheet.dart';
import 'case_tile.dart';

/// خانة «البلاغات» للأخصائي: على الجهاز (مسودات وبانتظار المزامنة)،
/// ثم المرسلة من الخادم (FR-22، FR-23، FR-25)
class MyCasesTab extends StatefulWidget {
  const MyCasesTab({super.key});

  @override
  State<MyCasesTab> createState() => _MyCasesTabState();
}

class _MyCasesTabState extends State<MyCasesTab> {
  final store = MyCases.instance;
  final local = Drafts.instance;

  @override
  void initState() {
    super.initState();
    if (!store.loaded) store.refresh();
    local.load();
  }

  Future<void> _refresh() async {
    await Future.wait([store.refresh(), Sync.instance.syncNow()]);
  }

  /// تأكيد الحذف بعد السحب
  Future<bool> _confirmDelete() async {
    final pal = Pal.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pal.goldBorder),
        ),
        content: Text(
          tr('local.delete_confirm'),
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
              tr('common.delete'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(tr('nav.list')),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([store, local]),
              builder: (context, _) {
                final hasLocal = local.items.isNotEmpty;

                return RefreshIndicator(
                  color: pal.gold,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 110 + bottom),
                    children: [
                      // ---------- على الجهاز ----------
                      if (hasLocal) ...[
                        Row(
                          children: [
                            Expanded(
                                child: SectionTitle(tr('local.title'))),
                            if (local.pending.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: TextButton.icon(
                                  onPressed: Sync.instance.syncNow,
                                  icon: const Icon(Icons.sync_rounded,
                                      size: 18),
                                  label: Text(tr('sync.now')),
                                  style: TextButton.styleFrom(
                                      foregroundColor: pal.gold),
                                ),
                              ),
                          ],
                        ),
                        for (final item in local.items) ...[
                          // اسحب يمين أو يسار للحذف، مع تأكيد
                          Dismissible(
                            key: ValueKey(item.clientId),
                            direction: DismissDirection.horizontal,
                            confirmDismiss: (_) => _confirmDelete(),
                            onDismissed: (_) => local.remove(item.clientId),
                            background: const _DeleteBg(),
                            secondaryBackground: const _DeleteBg(),
                            child: _LocalTile(
                              item: item,
                              onOpen: item.isPending
                                  ? null
                                  : () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => NewCaseScreen(
                                    type: item.draft.type,
                                    draft: item.draft,
                                    error: item.lastError,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],

                      // ---------- المرسلة ----------
                      if (hasLocal) SectionTitle(tr('list.sent_title')),
                      if (!store.loaded && store.loading)
                        Padding(
                          padding: const EdgeInsets.all(30),
                          child: Center(
                            child:
                            CircularProgressIndicator(color: pal.gold),
                          ),
                        )
                      else if (!store.loaded && store.error != null)
                        _Message(
                          icon: Icons.cloud_off_rounded,
                          text: tr('list.load_failed'),
                          action: tr('common.retry'),
                          onAction: store.refresh,
                        )
                      else if (store.items.isEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: hasLocal ? 10 : 110),
                            child: _Message(
                              icon: Icons.inbox_outlined,
                              text: tr('list.empty'),
                            ),
                          )
                        else ...[
                            for (final item in store.items) ...[
                              CaseTile(item: item),
                              const SizedBox(height: 10),
                            ],
                            if (store.hasMore)
                              Center(
                                child: store.loading
                                    ? Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                      color: pal.gold),
                                )
                                    : TextButton(
                                  onPressed: store.loadMore,
                                  style: TextButton.styleFrom(
                                      foregroundColor: pal.gold),
                                  child: Text(tr('list.more')),
                                ),
                              ),
                          ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
/// الخلفية الحمراء اللي تظهر أثناء السحب
class _DeleteBg extends StatelessWidget {
  const _DeleteBg();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kErrLine.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var k = 0; k < 2; k++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.delete_outline_rounded,
                    color: Colors.white, size: 22),
                const SizedBox(width: 6),
                Text(
                  tr('common.delete'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}


/// بلاغ على الجهاز: مسودة (تُفتح وتُكمل) أو بانتظار المزامنة
class _LocalTile extends StatelessWidget {
  final LocalCase item;
  final VoidCallback? onOpen;

  const _LocalTile({required this.item, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final d = item.draft;
    final chipColor =
    item.isPending ? const Color(0xFFE0A030) : const Color(0xFF8A8E98);

    return Material(
      color: pal.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.lastError != null
                  ? kErrLine.withValues(alpha: 0.5)
                  : pal.border,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
                ),
                child:
                Icon(caseTypeIcon(d.type), color: pal.gold, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.title.trim().isEmpty
                          ? tr('local.untitled')
                          : d.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: pal.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tr('type.${d.type}')} · '
                          '${DateFormat('yyyy-MM-dd HH:mm').format(item.updatedAt)}',
                      style: TextStyle(color: pal.muted, fontSize: 11.5),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: chipColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        tr(item.isPending ? 'local.pending' : 'local.draft'),
                        style: TextStyle(
                          color: chipColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    // سبب رفض الخادم (رجع مسودة ليُصحَّح)
                    if (item.lastError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.lastError!,
                        style: const TextStyle(color: kErr, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final Future<void> Function()? onAction;

  const _Message({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: pal.muted, size: 42),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.text, fontSize: 14.5),
            ),
            if (action != null) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: pal.gold),
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}