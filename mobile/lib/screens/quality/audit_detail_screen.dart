import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/quality.dart';
import '../../l10n/strings.dart';
import '../threads/thread_views.dart';
import 'audit_form_screen.dart';
import 'ncr_detail_screen.dart';
import 'ncr_form_screen.dart';
import 'quality_parts.dart';

/// UC-55: تفاصيل التدقيق وحالاته، ومساره (التدقيق بلا محادثة).
/// منه: تسجيل حالة عدم مطابقة (UC-31) ما دام لم يُغلق، وتصحيح المُرجَع.
class AuditDetailScreen extends StatefulWidget {
  final int id;
  final String referenceNo;

  const AuditDetailScreen({super.key, required this.id, required this.referenceNo});

  @override
  State<AuditDetailScreen> createState() => _AuditDetailScreenState();
}

class _AuditDetailScreenState extends State<AuditDetailScreen> {
  Audit? _a;
  String? _error;
  bool _loading = true;
  int _pathKey = 0; // يتجدد المسار بعد أي تغيير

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
      final a = await Quality.audit(widget.id);
      if (mounted) setState(() => _a = a);
    } catch (e) {
      if (mounted) setState(() => _error = Api.serverMessage(e) ?? tr('thread.load_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fix() async {
    final a = _a;
    if (a == null) return;
    final saved = await Navigator.of(context).push<Audit>(
      MaterialPageRoute(builder: (_) => AuditFormScreen(edit: a)),
    );
    if (saved != null && mounted) {
      setState(() {
        _a = saved;
        _pathKey++;
      });
      qSnack(context, tr('qa.resent_ok'));
    }
  }

  Future<void> _addNcr() async {
    final a = _a;
    if (a == null) return;
    final saved = await Navigator.of(context).push<Ncr>(
      MaterialPageRoute(builder: (_) => NcrFormScreen(auditId: a.id, auditRef: a.referenceNo)),
    );
    if (saved != null && mounted) {
      qSnack(context, tr('qa.ncr_sent_ok').replaceAll('{ref}', saved.referenceNo));
      _load();
    }
  }

  Future<void> _openNcr(NcrSummary n) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => NcrDetailScreen(id: n.id, referenceNo: n.referenceNo)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final a = _a;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: pal.bg,
        bottomNavigationBar: a != null && a.editable
            ? QBottomButton(label: tr('qa.fix_resend'), icon: Icons.edit_note_rounded, onPressed: _fix)
            : null,
        body: SafeArea(
          child: Column(
            children: [
              QHeader(
                title: a?.referenceNo ?? widget.referenceNo,
                subtitle: a == null ? null : '${tr('qa.type.${a.type}')} · ${tr('qa.stage.${a.stage}')}',
              ),
              TabBar(
                labelColor: pal.gold,
                unselectedLabelColor: pal.muted,
                indicatorColor: pal.gold,
                indicatorWeight: 2.5,
                dividerColor: pal.border,
                labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                tabs: [
                  Tab(text: tr('qa.tab_audit')),
                  Tab(text: tr('weekly.tab_path')),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _body(pal),
                    PathView(key: ValueKey('apath$_pathKey'), type: 'audit', id: widget.id),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(Pal pal) {
    final a = _a;
    if (_loading && a == null) {
      return Center(child: CircularProgressIndicator(color: pal.gold));
    }
    if (a == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          QBanner(color: qRed, icon: Icons.error_outline_rounded, title: _error ?? tr('thread.load_error')),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(tr('common.retry')),
          ),
        ],
      );
    }

    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (a.returned)
            QBanner(
              color: qOrange,
              icon: Icons.undo_rounded,
              title: tr('qa.returned_title'),
              text: a.returnReason,
            ),
          QSection(title: tr('qa.audit_data'), rows: [
            (tr('qa.audit_type'), tr('qa.type.${a.type}')),
            (tr('qa.discipline'), a.discipline == null ? null : tr('qa.disc.${a.discipline}')),
            (tr('qa.auditee'), a.auditee == null ? null : tr('qa.auditee.${a.auditee}')),
            (tr('qa.topic'), a.topic),
            (tr('qa.team'), a.team),
            (tr('qa.audit_date'), qDate(a.auditDate)),
            (tr('qa.result'), a.result),
            (tr('qa.recorded_by'), a.createdBy),
          ]),

          // حالات عدم المطابقة من هذا التدقيق
          QTitle(
            '${tr('qa.ncrs')} (${a.ncrs.length})',
            trailing: a.canAddNcr
                ? TextButton.icon(
                    onPressed: _addNcr,
                    icon: Icon(Icons.add_rounded, color: pal.gold, size: 20),
                    label: Text(tr('qa.add_ncr'),
                        style: TextStyle(color: pal.gold, fontWeight: FontWeight.w800)),
                  )
                : null,
          ),
          if (a.ncrs.isEmpty)
            QCard(
              child: Text(
                a.canAddNcr ? tr('qa.no_ncrs_hint') : tr('qa.no_ncrs'),
                style: TextStyle(color: pal.muted, fontSize: 13.5, height: 1.4),
              ),
            )
          else
            for (final n in a.ncrs) ...[
              NcrTile(ncr: n, onTap: () => _openNcr(n)),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

/// سطر حالة عدم مطابقة: الرقم، العنوان، التصنيف، المرحلة، الموعد
class NcrTile extends StatelessWidget {
  final NcrSummary ncr;
  final VoidCallback onTap;

  const NcrTile({super.key, required this.ncr, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final n = ncr;
    return QCard(
      onTap: onTap,
      borderColor: n.returned ? qOrange.withValues(alpha: 0.5) : (n.isLate ? qRed.withValues(alpha: 0.5) : null),
      child: Row(
        children: [
          Icon(Icons.report_gmailerrorred_rounded, color: n.isLate ? qRed : pal.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(n.referenceNo,
                    style: TextStyle(color: pal.text, fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(n.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: pal.text, fontSize: 13.5)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ClassTag(n.classification),
                    StageTag(n.stage, late: n.isLate),
                    if (n.dueDate != null)
                      Text('${tr('qa.due_date')}: ${qDate(n.dueDate)}',
                          style: TextStyle(color: pal.muted, fontSize: 11.5)),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: pal.muted, size: 22),
        ],
      ),
    );
  }
}