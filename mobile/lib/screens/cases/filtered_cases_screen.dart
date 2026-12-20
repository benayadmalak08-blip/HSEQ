import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/my_cases.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import 'case_tile.dart';

/// بلاغات الأخصائي حسب الحالة أو النوع (من مربعات الرئيسية)
class FilteredCasesScreen extends StatefulWidget {
  final String title;

  /// مثل {'status': 'review'} أو {'type': 'UA'}
  final Map<String, String> query;

  const FilteredCasesScreen({
    super.key,
    required this.title,
    required this.query,
  });

  @override
  State<FilteredCasesScreen> createState() => _FilteredCasesScreenState();
}

class _FilteredCasesScreenState extends State<FilteredCasesScreen> {
  final List<CaseSummary> _items = [];
  int _page = 0;
  int _lastPage = 1;
  int _total = 0;
  bool _loading = false;
  bool _loaded = false;
  Object? _error;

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
      final res = await Api.dio.get(
        '/cases/mine',
        queryParameters: {...widget.query, 'page': _page + 1},
      );
      final data = Map<String, dynamic>.from(res.data as Map);
      if (!mounted) return;
      setState(() {
        _page = (data['current_page'] as num?)?.toInt() ?? _page + 1;
        _lastPage = (data['last_page'] as num?)?.toInt() ?? _page;
        _total = (data['total'] as num?)?.toInt() ?? _total;
        _items.addAll((data['data'] as List? ?? const [])
            .map((e) => CaseSummary.fromJson(Map<String, dynamic>.from(e))));
        _loaded = true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    Widget body;
    if (!_loaded && _loading) {
      body = Center(child: CircularProgressIndicator(color: pal.gold));
    } else if (!_loaded && _error != null) {
      body = _Message(
        icon: Icons.cloud_off_rounded,
        text: tr('list.load_failed'),
        action: tr('common.retry'),
        onAction: _refresh,
      );
    } else if (_items.isEmpty) {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          _Message(icon: Icons.inbox_outlined, text: tr('list.none_here')),
        ],
      );
    } else {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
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

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: pal.text, size: 24),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            color: pal.text,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (_loaded)
                          Text(
                            '$_total ${tr('home.reports_unit')}',
                            style: TextStyle(color: pal.gold, fontSize: 12.5),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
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