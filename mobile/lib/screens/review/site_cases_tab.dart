import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/my_cases.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../cases/case_tile.dart';

/// المنسق: كل بلاغات الحقل مع التصفية حسب الحالة والنوع (FR-26، UC-47)
class SiteCasesTab extends StatefulWidget {
  const SiteCasesTab({super.key});

  @override
  State<SiteCasesTab> createState() => _SiteCasesTabState();
}

class _SiteCasesTabState extends State<SiteCasesTab> {
  static const _statuses = ['pending', 'returned', 'review', 'exec', 'closed'];
  static const _types = ['UA', 'UC', 'NM', 'INC'];

  final List<CaseSummary> _items = [];
  Map<String, int> _counts = {};
  int _page = 0;
  int _lastPage = 1;
  bool _loading = false;
  bool _loaded = false;
  Object? _error;

  String? _status; // null = الكل
  String? _type; // null = كل الأنواع

  bool get _hasMore => _page < _lastPage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _refresh() async {
    _page = 0;
    _lastPage = 1;
    _items.clear();
    await _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.dio.get('/review/cases', queryParameters: {
        if (_status != null) 'status': _status,
        if (_type != null) 'type': _type,
        'page': _page + 1,
      });
      final data = Map<String, dynamic>.from(res.data as Map);
      if (!mounted) return;
      setState(() {
        _page = (data['current_page'] as num?)?.toInt() ?? _page + 1;
        _lastPage = (data['last_page'] as num?)?.toInt() ?? _page;
        _items.addAll((data['data'] as List? ?? const [])
            .map((e) => CaseSummary.fromJson(Map<String, dynamic>.from(e))));
        if (data['counts'] is Map) {
          _counts = Map<String, dynamic>.from(data['counts'] as Map)
              .map((k, v) => MapEntry(k, int.tryParse('$v') ?? 0));
        }
        _loaded = true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setStatus(String? s) {
    if (_status == s) return;
    setState(() => _status = s);
    _refresh();
  }

  void _setType(String? t) {
    setState(() => _type = _type == t ? null : t);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => onTap(),
            selectedColor: kBronze.withValues(alpha: 0.25),
            labelStyle: TextStyle(color: pal.text, fontSize: 12.5),
            side: BorderSide(color: pal.border),
            backgroundColor: pal.surface,
          ),
        );

    Widget body;
    if (!_loaded && _loading) {
      body = Center(child: CircularProgressIndicator(color: pal.gold));
    } else if (!_loaded && _error != null) {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          _Note(icon: Icons.cloud_off_rounded, text: tr('list.load_failed')),
        ],
      );
    } else if (_items.isEmpty) {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          _Note(icon: Icons.inbox_outlined, text: tr('list.none_here')),
        ],
      );
    } else {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(18, 4, 18, 110 + bottom),
        children: [
          for (final item in _items) ...[
            CaseTile(item: item),
            const SizedBox(height: 10),
          ],
          if (_hasMore)
            Center(
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.all(12),
                      child: CircularProgressIndicator(color: pal.gold),
                    )
                  : TextButton(
                      onPressed: _load,
                      style: TextButton.styleFrom(foregroundColor: pal.gold),
                      child: Text(tr('list.more')),
                    ),
            ),
        ],
      );
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(tr('site.cases_title')),
          // الحالة
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                chip('${tr('notif.all')} (${_counts['all'] ?? 0})',
                    _status == null, () => _setStatus(null)),
                for (final s in _statuses)
                  chip('${tr('site.st.$s')} (${_counts[s] ?? 0})',
                      _status == s, () => _setStatus(s)),
              ],
            ),
          ),
          // النوع
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final t in _types)
                  chip(tr('type.$t'), _type == t, () => _setType(t)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: pal.gold,
              onRefresh: _refresh,
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Note({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Column(
      children: [
        Icon(icon, color: pal.muted, size: 42),
        const SizedBox(height: 10),
        Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(color: pal.muted, fontSize: 14)),
      ],
    );
  }
}