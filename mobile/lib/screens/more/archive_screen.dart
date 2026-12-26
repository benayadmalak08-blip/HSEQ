import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/archive.dart';
import '../../core/monthly_reports.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../cases/case_detail_screen.dart';
import '../report/risk_matrix.dart';
import '../report/type_sheet.dart';
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';

/// الأرشيف للقراءة فقط (UC-25): قسمان، بحث بالرقم/العنوان/المكان، وفلتر السنة
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _search = TextEditingController();
  Timer? _debounce;
  String _q = '';
  int? _year;

  // البلاغات
  final List<ArchivedCase> _cases = [];
  List<int> _caseYears = [];
  int _page = 0;
  int _lastPage = 1;
  bool _casesLoading = false;
  Object? _casesError;

  // التقارير
  List<ArchivedReport> _reports = [];
  List<int> _reportYears = [];
  bool _reportsLoading = false;
  Object? _reportsError;

  bool get _onCases => _tabs.index == 0;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) return;
      setState(() => _year = null); // كل قسم له سنواته
      _reload();
    });
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _q = v.trim();
      _reload();
    });
  }

  Future<void> _reload() async {
    if (_onCases) {
      _cases.clear();
      _page = 0;
      _lastPage = 1;
      await _loadCases();
    } else {
      await _loadReports();
    }
  }

  Future<void> _loadCases() async {
    if (_casesLoading || (_page > 0 && _page >= _lastPage)) return;
    setState(() {
      _casesLoading = true;
      _casesError = null;
    });
    try {
      final (items, years, last) =
      await Archive.cases(q: _q, year: _year, page: _page + 1);
      if (!mounted) return;
      setState(() {
        _cases.addAll(items);
        _caseYears = years;
        _page++;
        _lastPage = last;
      });
    } catch (e) {
      if (mounted) setState(() => _casesError = e);
    } finally {
      if (mounted) setState(() => _casesLoading = false);
    }
  }

  Future<void> _loadReports() async {
    setState(() {
      _reportsLoading = true;
      _reportsError = null;
    });
    try {
      final (items, years) = await Archive.reports(q: _q, year: _year);
      if (!mounted) return;
      setState(() {
        _reports = items;
        _reportYears = years;
      });
    } catch (e) {
      if (mounted) setState(() => _reportsError = e);
    } finally {
      if (mounted) setState(() => _reportsLoading = false);
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openReport(ArchivedReport r) async {
    try {
      Widget? page;
      switch (r.kind) {
        case 'weekly':
          page = WeeklyReportScreen(report: await WeeklyReports.get(r.id));
        case 'monthly':
          page = MonthlyReportScreen(report: await MonthlyReports.get(r.id));
        case 'legacy':
          if (r.url == null) return;
          final ok = await launchUrl(Uri.parse(Archive.fullUrl(r.url!)),
              mode: LaunchMode.externalApplication);
          if (!ok) _snack(tr('arch.pdf_failed'));
          return;
      }
      if (page == null || !mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
    } catch (e) {
      if (mounted) _snack(Api.serverMessage(e) ?? tr('notif.open_failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final years = _onCases ? _caseYears : _reportYears;

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            // الرأس
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: pal.text, size: 24),
                  ),
                  Text(
                    tr('arch.title'),
                    style: TextStyle(
                        color: pal.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(left: 12, right: 12),
                    child: Text(tr('arch.read_only'),
                        style: TextStyle(color: pal.muted, fontSize: 12)),
                  ),
                ],
              ),
            ),

            // القسمان
            TabBar(
              controller: _tabs,
              labelColor: pal.gold,
              unselectedLabelColor: pal.muted,
              indicatorColor: pal.gold,
              tabs: [
                Tab(text: tr('arch.cases')),
                Tab(text: tr('arch.reports')),
              ],
            ),

            // البحث
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: TextField(
                controller: _search,
                onChanged: _onSearch,
                style: TextStyle(color: pal.text),
                decoration: InputDecoration(
                  hintText: tr('arch.search_hint'),
                  hintStyle: TextStyle(color: pal.muted, fontSize: 13.5),
                  prefixIcon: Icon(Icons.search_rounded, color: pal.muted),
                  filled: true,
                  fillColor: pal.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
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

            // فلتر السنة
            if (years.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final y in <int?>[null, ...years]) ...[
                      ChoiceChip(
                        label: Text(y == null ? tr('notif.all') : '$y'),
                        selected: _year == y,
                        onSelected: (_) {
                          setState(() => _year = y);
                          _reload();
                        },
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
              child: TabBarView(
                controller: _tabs,
                children: [_casesList(pal), _reportsList(pal)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _casesList(Pal pal) {
    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (s) {
          if (s.metrics.extentAfter < 200) _loadCases();
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            if (_cases.isEmpty && _casesLoading)
              _loader(pal)
            else if (_casesError != null && _cases.isEmpty)
              _ArchEmpty(text: tr('arch.load_failed'))
            else if (_cases.isEmpty)
                _ArchEmpty(text: tr('arch.empty'))
              else
                for (final c in _cases) ...[
                  _CaseRow(
                    c: c,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => CaseDetailScreen(
                        id: c.id,
                        referenceNo: c.referenceNo,
                        archived: true,
                      ),
                    )),
                  ),
                  const SizedBox(height: 10),
                ],
            if (_cases.isNotEmpty && _casesLoading) _loader(pal),
          ],
        ),
      ),
    );
  }

  Widget _reportsList(Pal pal) {
    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (_reportsLoading)
            _loader(pal)
          else if (_reportsError != null)
            _ArchEmpty(text: tr('arch.load_failed'))
          else if (_reports.isEmpty)
              _ArchEmpty(text: tr('arch.empty'))
            else
              for (final r in _reports) ...[
                _ReportRow(r: r, onTap: () => _openReport(r)),
                const SizedBox(height: 10),
              ],
        ],
      ),
    );
  }

  Widget _loader(Pal pal) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Center(child: CircularProgressIndicator(color: pal.gold)),
  );
}

class _CaseRow extends StatelessWidget {
  final ArchivedCase c;
  final VoidCallback onTap;

  const _CaseRow({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final rc = c.riskLevel == null ? pal.muted : riskColor(c.riskLevel!);

    return _Box(
      onTap: onTap,
      icon: caseTypeIcon(c.type),
      top: c.referenceNo,
      badge: c.riskScore == null
          ? null
          : Text(
        '${c.riskScore} · ${tr('risk.${c.riskLevel}')}',
        style: TextStyle(
            color: rc, fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
      middle: c.title,
      bottom: [
        if (c.location.isNotEmpty) c.location,
        if (c.eventDate != null) c.eventDate!.split('T').first,
      ].join('  ·  '),
    );
  }
}

class _ReportRow extends StatelessWidget {
  final ArchivedReport r;
  final VoidCallback onTap;

  const _ReportRow({required this.r, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final (IconData icon, String kind) = switch (r.kind) {
      'weekly' => (Icons.view_week_outlined, tr('arch.kind.weekly')),
      'monthly' => (Icons.calendar_month_outlined, tr('arch.kind.monthly')),
      _ => (Icons.picture_as_pdf_outlined, tr('arch.kind.legacy')),
    };

    return _Box(
      onTap: onTap,
      icon: icon,
      top: r.title,
      badge: Text(kind,
          style: TextStyle(
              color: pal.gold, fontSize: 11.5, fontWeight: FontWeight.w800)),
      middle: r.kind == 'legacy'
          ? tr('arch.legacy_type.${r.period}')
          : r.period,
      bottom: '',
    );
  }
}

/// بطاقة سطر في الأرشيف
class _Box extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final String top;
  final Widget? badge;
  final String middle;
  final String bottom;

  const _Box({
    required this.onTap,
    required this.icon,
    required this.top,
    required this.badge,
    required this.middle,
    required this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: pal.border),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
              ),
              child: Icon(icon, color: pal.gold, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(top,
                            style: TextStyle(
                                color: pal.text,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800)),
                      ),
                      if (badge != null) badge!,
                    ],
                  ),
                  if (middle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(middle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: pal.text, fontSize: 13.5)),
                  ],
                  if (bottom.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(bottom,
                        style: TextStyle(color: pal.muted, fontSize: 11.5)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchEmpty extends StatelessWidget {
  final String text;

  const _ArchEmpty({required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(Icons.inventory_2_outlined, color: pal.muted, size: 44),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 14)),
        ],
      ),
    );
  }
}