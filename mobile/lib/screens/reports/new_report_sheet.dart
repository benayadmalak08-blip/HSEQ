import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/monthly_reports.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import 'reports_tab.dart';

/// نتيجة «تقرير جديد»: التقرير المُنشأ، أو رقم التقرير الموجود للفترة
class NewReportResult {
  final WeeklyReport? weekly;
  final MonthlyReport? monthly;
  final int? existingId;

  const NewReportResult({this.weekly, this.monthly, this.existingId});
}

/// نافذة «تقرير جديد». النوع يأتي من التبويب المفتوح (أسبوعية أو شهرية):
/// أسبوعي (UC-17): يوم في الأسبوع ← إنشاء
/// شهري (UC-36): شهر انتهى ← إنشاء
Future<NewReportResult?> showNewReportSheet(BuildContext context,
    {bool monthly = false}) {
  final pal = Pal.of(context);
  return showModalBottomSheet<NewReportResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: pal.dark ? const Color(0xFF15161A) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NewReportSheet(monthly: monthly),
  );
}

/// «2026-11» ← «نوفمبر 2026»
String monthName(String ym) {
  final p = ym.split('-');
  if (p.length < 2) return ym;
  return '${tr('mon.${int.parse(p[1])}')} ${p[0]}';
}

class _NewReportSheet extends StatefulWidget {
  final bool monthly;

  const _NewReportSheet({required this.monthly});

  @override
  State<_NewReportSheet> createState() => _NewReportSheetState();
}

class _NewReportSheetState extends State<_NewReportSheet> {
  // أسبوعي: أي يوم في الأسبوع
  DateTime _day = DateTime.now();
  PeriodInfo? _week;

  // شهري: آخر 12 شهرًا انتهت، الأحدث أولًا
  late final List<String> _months = _endedMonths();
  late String _month = _months.first;
  MonthPeriod? _monthInfo;

  bool _loading = false;
  bool _creating = false;
  String? _error;

  bool get _monthly => widget.monthly;

  @override
  void initState() {
    super.initState();
    _loadPeriod(); // الفترة الافتراضية جاهزة من البداية
  }

  static List<String> _endedMonths() {
    final now = DateTime.now();
    return [
      for (var i = 1; i <= 12; i++)
            () {
          final d = DateTime(now.year, now.month - i, 1);
          return '${d.year}-${d.month.toString().padLeft(2, '0')}';
        }(),
    ];
  }

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  int? get _existingId => _monthly ? _monthInfo?.existingId : _week?.existingId;

  bool get _ready => _monthly ? _monthInfo != null : _week != null;

  Future<void> _loadPeriod() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_monthly) {
        final p = await MonthlyReports.period(_month);
        if (mounted) setState(() => _monthInfo = p);
      } else {
        final p = await WeeklyReports.period(_ymd(_day));
        if (mounted) setState(() => _week = p);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _week = null;
          _monthInfo = null;
          _error = Api.serverMessage(e) ?? tr('reports.load_error');
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: now, // لا يُنشأ تقرير لأسبوع لم يبدأ بعد
    );
    if (picked == null) return;
    setState(() => _day = picked);
    await _loadPeriod();
  }

  Future<void> _pickMonth(String ym) async {
    if (ym == _month || _loading) return;
    setState(() => _month = ym);
    await _loadPeriod();
  }

  Future<void> _create() async {
    if (_creating || !_ready) return;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final NewReportResult res = _monthly
          ? NewReportResult(monthly: await MonthlyReports.create(_month))
          : NewReportResult(weekly: await WeeklyReports.create(_ymd(_day)));
      if (mounted) Navigator.of(context).pop(res);
    } on ReportExists catch (e) {
      // FR-51 وFR-56: أنشأه أحد قبل لحظات ← نفتح الموجود
      if (mounted) Navigator.of(context).pop(NewReportResult(existingId: e.existingId));
    } catch (e) {
      if (mounted) {
        setState(() => _error = Api.serverMessage(e) ?? tr('reports.open_error'));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final exists = _existingId != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 10, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // مقبض السحب
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: pal.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(
                tr(_monthly ? 'new.title_monthly' : 'new.title_weekly'),
                style: TextStyle(
                  color: pal.text,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),

              // ---------- الفترة ----------
              _Label(tr(_monthly ? 'new.pick_month' : 'new.period')),
              if (_monthly) _monthGrid(pal) else _dayPicker(pal),
              const SizedBox(height: 12),

              // ---------- معلومات الفترة المختارة ----------
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Center(child: CircularProgressIndicator(color: pal.gold)),
                )
              else if (_monthly && _monthInfo != null)
                _monthBox(pal, _monthInfo!)
              else if (!_monthly && _week != null)
                  _weekBox(pal, _week!),
              if (_error != null) ...[
                const SizedBox(height: 10),
                ErrorBox(_error!),
              ],
              const SizedBox(height: 18),

              // ---------- الزر ----------
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: !_ready || _loading || _creating
                      ? null
                      : exists
                      ? () => Navigator.of(context)
                      .pop(NewReportResult(existingId: _existingId))
                      : _create,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBronze,
                    foregroundColor: kBronzeInk,
                    disabledBackgroundColor: kBronze.withValues(alpha: 0.35),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _creating
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: kBronzeInk),
                  )
                      : Text(
                    exists ? tr('new.open_existing') : tr('new.create'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- أسبوعي ----------

  Widget _dayPicker(Pal pal) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: _loading || _creating ? null : _pickDay,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: pal.goldBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.event_outlined, color: pal.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${tr('new.pick_day')}: ${dmy(_ymd(_day))}',
              style: TextStyle(color: pal.text, fontSize: 14),
            ),
          ),
          Icon(Icons.edit_calendar_outlined, color: pal.muted, size: 19),
        ],
      ),
    ),
  );

  Widget _weekBox(Pal pal, PeriodInfo p) => _InfoBox(
    title: '${tr('new.week')} ${p.weekNo}: '
        '${dm(p.periodFrom)} – ${dmy(p.periodTo)}',
    due: '${tr('reports.due')}: ${dmy(p.dueDate)}  ·  ${p.referenceNo}',
    late: p.isLate,
    exists: p.existingId != null ? tr('new.exists') : null,
  );

  // ---------- شهري ----------

  Widget _monthGrid(Pal pal) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final ym in _months)
        GestureDetector(
          onTap: _creating ? null : () => _pickMonth(ym),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: ym == _month
                  ? kBronze.withValues(alpha: 0.16)
                  : pal.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: ym == _month ? pal.goldBorder : pal.border,
              ),
            ),
            child: Text(
              monthName(ym),
              style: TextStyle(
                color: ym == _month ? pal.gold : pal.text,
                fontSize: 13,
                fontWeight: ym == _month ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
    ],
  );

  Widget _monthBox(Pal pal, MonthPeriod p) {
    final pending = p.pendingWeeks.length;
    return _InfoBox(
      title: '${tr('new.month')}: ${monthName(p.month)}',
      due: '${tr('reports.due')}: ${dmy(p.dueDate)}  ·  ${p.referenceNo}',
      late: p.isLate,
      exists: p.existingId != null ? tr('new.exists_month') : null,
      // مسار 2أ: أسابيع لم تُعتمد ← تنبيه، والإنشاء مسموح
      warning: p.existingId == null && pending > 0
          ? tr('mo.weeks_pending').replaceAll('{n}', '$pending')
          : null,
    );
  }
}

/// مربع معلومات الفترة المختارة
class _InfoBox extends StatelessWidget {
  final String title;
  final String due;
  final bool late;
  final String? exists;
  final String? warning;

  const _InfoBox({
    required this.title,
    required this.due,
    required this.late,
    this.exists,
    this.warning,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kBronze.withValues(alpha: pal.dark ? 0.08 : 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: pal.text,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            due,
            style: TextStyle(
              color: late ? kErrLine : pal.muted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (late && exists == null) ...[
            const SizedBox(height: 8),
            Text(
              tr('new.late_note'),
              style: const TextStyle(color: kErrLine, fontSize: 12.5, height: 1.4),
            ),
          ],
          if (warning != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, color: kWarn, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    warning!,
                    style: const TextStyle(color: kWarn, fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ],
          if (exists != null) ...[
            const SizedBox(height: 8),
            Text(
              exists!,
              style: const TextStyle(
                color: kWarn,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: pal.muted,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}