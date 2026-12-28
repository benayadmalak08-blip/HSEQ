import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/quality.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import 'audit_detail_screen.dart';
import 'audit_form_screen.dart';
import 'ncr_detail_screen.dart';
import 'quality_parts.dart';

/// UC-32: تدقيقات الحقل، ومع كل تدقيق حالاته بأرقامها ومراحلها.
/// البحث برقم التدقيق أو الحالة أو العنوان، والتصفية حسب النوع والمرحلة (FR-106).
class QualityScreen extends StatefulWidget {
  const QualityScreen({super.key});

  @override
  State<QualityScreen> createState() => _QualityScreenState();
}

/// فلاتر المرحلة: null = الكل
const _stages = <String?>[null, 'SiteCoordinator', 'QualityReview', 'ManagerApproval', 'InExecution', 'Closed'];

class _QualityScreenState extends State<QualityScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String? _type; // null | Internal | External
  String? _discipline;
  String? _stage;

  final List<Audit> _items = [];
  int? _next = 1;
  bool _loading = false;
  String? _error;
  int _gen = 0; // يتجاهل ردًا قديمًا لو تغيّر البحث

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _items.clear();
    _next = 1;
    await _more();
  }

  Future<void> _more() async {
    final page = _next;
    if (page == null || (_loading && page != 1)) return;
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await Quality.list(
        q: _search.text,
        type: _type,
        discipline: _discipline,
        stage: _stage,
        page: page,
      );
      if (!mounted || gen != _gen) return;
      setState(() {
        if (page == 1) _items.clear();
        _items.addAll(p.items);
        _next = p.nextPage;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() => _error = Api.isNetworkError(e)
          ? tr('qa.need_net')
          : (Api.serverMessage(e) ?? tr('thread.load_error')));
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  Future<void> _newAudit() async {
    final a = await Navigator.of(context).push<Audit>(
      MaterialPageRoute(builder: (_) => const AuditFormScreen()),
    );
    if (a == null || !mounted) return;
    qSnack(context, tr('qa.audit_sent_ok').replaceAll('{ref}', a.referenceNo));
    _reload();
    // افتح التدقيق مباشرة، ومنه تُسجَّل حالات عدم المطابقة لو ظهرت (UC-19 مسار 4أ)
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AuditDetailScreen(id: a.id, referenceNo: a.referenceNo)),
    );
    if (mounted) _reload();
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      backgroundColor: pal.bg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newAudit,
        backgroundColor: kBronze,
        foregroundColor: kBronzeInk,
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('qa.new_audit'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            QHeader(title: tr('qa.title')),

            // البحث
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: _onSearch,
                style: TextStyle(color: pal.text, fontSize: 14.5),
                cursorColor: pal.gold,
                decoration: InputDecoration(
                  hintText: tr('qa.search_hint'),
                  hintStyle: TextStyle(color: pal.muted, fontSize: 13.5),
                  prefixIcon: Icon(Icons.search_rounded, color: pal.muted),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _search.clear();
                            _reload();
                          },
                          icon: Icon(Icons.close_rounded, color: pal.muted),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: pal.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: pal.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: pal.border),
                  ),
                ),
              ),
            ),

            // النوع
            _Chips(
              values: const [null, 'Internal', 'External'],
              selected: _type,
              label: (v) => v == null ? tr('qa.all_types') : tr('qa.type.$v'),
              onSelect: (v) {
                setState(() => _type = v);
                _reload();
              },
            ),
            const SizedBox(height: 6),
            // المجال
            _Chips(
              values: const [null, ...qDisciplines],
              selected: _discipline,
              label: (v) => v == null ? tr('qa.all_disciplines') : tr('qa.disc.$v'),
              onSelect: (v) {
                setState(() => _discipline = v);
                _reload();
              },
            ),
            const SizedBox(height: 6),
            // المرحلة
            _Chips(
              values: _stages,
              selected: _stage,
              label: (v) => v == null ? tr('qa.all_stages') : tr('qa.stage.$v'),
              onSelect: (v) {
                setState(() => _stage = v);
                _reload();
              },
            ),
            const SizedBox(height: 6),

            Expanded(child: _list(pal)),
          ],
        ),
      ),
    );
  }

  Widget _list(Pal pal) {
    if (_loading && _items.isEmpty) {
      return Center(child: CircularProgressIndicator(color: pal.gold));
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          QBanner(color: qRed, icon: Icons.error_outline_rounded, title: _error!),
          TextButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(tr('common.retry')),
          ),
        ],
      );
    }

    final filtered =
        _search.text.trim().isNotEmpty || _type != null || _discipline != null || _stage != null;

    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (s) {
          if (s.metrics.pixels > s.metrics.maxScrollExtent - 200) _more();
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
          children: [
            if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Column(
                  children: [
                    Icon(Icons.verified_outlined, color: pal.muted, size: 44),
                    const SizedBox(height: 10),
                    Text(
                      filtered ? tr('qa.no_results') : tr('qa.empty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: pal.muted, fontSize: 14, height: 1.5),
                    ),
                  ],
                ),
              )
            else
              for (final a in _items) ...[
                _AuditCard(
                  audit: a,
                  onOpen: () => _open(AuditDetailScreen(id: a.id, referenceNo: a.referenceNo)),
                  onOpenNcr: (n) => _open(NcrDetailScreen(id: n.id, referenceNo: n.referenceNo)),
                ),
                const SizedBox(height: 10),
              ],
            if (_loading && _items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator(color: pal.gold)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  final List<String?> values;
  final String? selected;
  final String Function(String?) label;
  final ValueChanged<String?> onSelect;

  const _Chips({required this.values, required this.selected, required this.label, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final v in values) ...[
            ChoiceChip(
              label: Text(label(v)),
              selected: selected == v,
              onSelected: (_) => onSelect(v),
              showCheckmark: false,
              labelStyle: TextStyle(
                color: selected == v ? kBronzeInk : pal.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
              selectedColor: kBronze,
              backgroundColor: pal.surface,
              side: BorderSide(color: selected == v ? kBronze : pal.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// بطاقة تدقيق: رقمه وموضوعه ومرحلته، وتحته حالاته
class _AuditCard extends StatelessWidget {
  final Audit audit;
  final VoidCallback onOpen;
  final ValueChanged<NcrSummary> onOpenNcr;

  const _AuditCard({required this.audit, required this.onOpen, required this.onOpenNcr});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final a = audit;

    return QCard(
      borderColor: a.returned ? qOrange.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Icon(Icons.verified_outlined, color: pal.gold, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.referenceNo,
                          style: TextStyle(color: pal.text, fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(a.topic,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: pal.text, fontSize: 13.5)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StageTag(a.stage),
                          Text(
                              [
                                tr('qa.type.${a.type}'),
                                if (a.discipline != null) tr('qa.disc.${a.discipline}'),
                                qDate(a.auditDate),
                              ].join(' · '),
                              style: TextStyle(color: pal.muted, fontSize: 11.5)),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: pal.muted, size: 22),
              ],
            ),
          ),
          if (a.returned && (a.returnReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${tr('qa.return_reason')}: ${a.returnReason}',
                style: const TextStyle(color: qOrange, fontSize: 12.5)),
          ],
          if (a.ncrs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: pal.border),
            for (final n in a.ncrs)
              InkWell(
                onTap: () => onOpenNcr(n),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.report_gmailerrorred_rounded,
                          color: n.isLate ? qRed : pal.muted, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${n.referenceNo} · ${n.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: pal.text, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 6),
                      StageTag(n.stage, late: n.isLate),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}