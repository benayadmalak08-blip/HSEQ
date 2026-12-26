import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import 'reports_tab.dart';

/// قطع التقرير الأسبوعي المشتركة بين شاشة التعبئة وشاشة المعاينة:
/// رأس القسم، الأقسام الرمادية (آلية)، الجداول البيضاء (يدوية)،
/// والمعدات والأنشطة للعرض فقط.

// ============================================================
// رأس القسم: رقمه في نموذج الشركة + اسمه + آلي أو يدوي
// ============================================================

class WSectionHeader extends StatelessWidget {
  final int no;
  final String title;
  final bool auto; // رمادي (آلي) أو أبيض (يدوي)

  const WSectionHeader({
    super.key,
    required this.no,
    required this.title,
    required this.auto,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, top: 22, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: auto
                  ? pal.muted.withValues(alpha: 0.16)
                  : kBronze.withValues(alpha: 0.14),
            ),
            child: Text(
              '$no',
              style: TextStyle(
                color: auto ? pal.muted : pal.gold,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: pal.text,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          // قفل = لا يُعدَّل، قلم = تعبّئه أنت
          Icon(
            auto ? Icons.lock_outline_rounded : Icons.edit_outlined,
            color: auto ? pal.muted : pal.gold,
            size: 17,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// الأقسام الرمادية (1 و3 و10): للعرض فقط
// ============================================================

/// صندوق رمادي: يميّز ما يحسبه النظام عن ما يعبّئه الأخصائي
class AutoBox extends StatelessWidget {
  final Widget child;

  const AutoBox({super.key, required this.child});

  static Color bg(Pal pal) =>
      pal.dark ? const Color(0x0DFFFFFF) : const Color(0xFFE9EAEE);

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg(pal),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.border),
      ),
      child: child,
    );
  }
}

/// رقم أو «—» إذا لم يتوفر
String fmtNum(num? v) {
  if (v == null) return '—';
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toString();
}

/// أسطر «الاسم ← الرقم»
class AutoRows extends StatelessWidget {
  final String? title;
  final List<AutoRow> rows;

  const AutoRows({super.key, this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              title!,
              style: TextStyle(
                color: pal.gold,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    lbl('wk.a.${r.key}', r.label),
                    style: TextStyle(color: pal.text, fontSize: 13.5),  ),
                ),
                const SizedBox(width: 10),
                Text(
                  fmtNum(r.value),
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// القسم 1: HSEQ Statistics
class StatisticsCard extends StatelessWidget {
  final WeeklyAuto auto;

  const StatisticsCard({super.key, required this.auto});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    Widget line() => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Divider(height: 1, color: pal.border),
    );
    return AutoBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AutoRows(title: tr('weekly.s1_incidents'), rows: auto.incidents),
          line(),
          AutoRows(title: tr('weekly.s1_accidents'), rows: auto.accidents),
          line(),
          AutoRows(
              title: tr('weekly.s1_observations'), rows: auto.observations),
        ],
      ),
    );
  }
}

/// القسم 10: Accidents, Incident & near miss (Brief descriptions)
class BriefCard extends StatelessWidget {
  final List<BriefRow> rows;

  const BriefCard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    if (rows.isEmpty) {
      return AutoBox(
        child: Text(
          tr('weekly.no_incidents'),
          style: TextStyle(color: pal.muted, fontSize: 13.5),
        ),
      );
    }
    return AutoBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: pal.border),
              ),
            // الرقم المرجعي + النوع + التاريخ والوقت
            Row(
              children: [
                Expanded(
                  child: Text(
                    rows[i].referenceNo,
                    style: TextStyle(
                      color: pal.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${tr('type.${rows[i].type}')} · ${dmy(rows[i].date)}'
                      '${rows[i].time != null ? ' @ ${rows[i].time}' : ''}',
                  style: TextStyle(color: pal.muted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              rows[i].title,
              style: TextStyle(
                color: pal.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if ((rows[i].description ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                rows[i].description!,
                style: TextStyle(color: pal.muted, fontSize: 13, height: 1.4),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ============================================================
// الأقسام البيضاء (2 و4 و5 و6 و7): جداول أرقام
// editable = false ← تُعرض الأرقام فقط (المعاينة، أو تقرير مُرسل)
// ============================================================

class ManualSectionCard extends StatefulWidget {
  final WeeklyReport report;
  final WSection section;
  final bool editable;
  final VoidCallback? onChanged;

  const ManualSectionCard({
    super.key,
    required this.report,
    required this.section,
    required this.editable,
    this.onChanged,
  });

  @override
  State<ManualSectionCard> createState() => _ManualSectionCardState();
}

class _ManualSectionCardState extends State<ManualSectionCard> {
  final Map<String, TextEditingController> _ctrls = {};

  String get _s => widget.section.key;

  TextEditingController _ctrl(String t, String r, String c) =>
      _ctrls.putIfAbsent('$t|$r|$c', () {
        final v = widget.report.value(_s, t, r, c);
        // 0 يظهر خانة فارغة (والتلميح 0) حتى لا يُمسح قبل الكتابة
        return TextEditingController(text: v == 0 ? '' : '$v');
      });

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// خانة رقم (أو الرقم فقط في وضع العرض)
  Widget _cell(Pal pal, String t, String r, String c) {
    if (!widget.editable) {
      return _box(pal, '${widget.report.value(_s, t, r, c)}');
    }
    return TextField(
      controller: _ctrl(t, r, c),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly, // أرقام صحيحة فقط، بدون سالب
        LengthLimitingTextInputFormatter(6),
      ],
      textAlign: TextAlign.center,
      style: TextStyle(
        color: pal.text,
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
      ),
      cursorColor: pal.gold,
      decoration: fieldDecoration(pal).copyWith(
        hintText: '0',
        hintStyle: TextStyle(color: pal.muted.withValues(alpha: 0.6)),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      ),
      onChanged: (v) {
        widget.report.setValue(_s, t, r, c, int.tryParse(v) ?? 0);
        setState(() {}); // تحديث المجاميع
        widget.onChanged?.call();
      },
    );
  }

  /// صندوق رقم للعرض فقط (المجاميع، ووضع العرض)
  Widget _box(Pal pal, String text, {bool bold = false}) => Container(
    height: 46,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AutoBox.bg(pal),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: pal.border),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: bold ? pal.gold : pal.text,
        fontSize: 14.5,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
      ),
    ),
  );

  Widget _label(Pal pal, String text, {bool small = false}) => Text(
    text,
    textAlign: small ? TextAlign.center : TextAlign.start,
    maxLines: small ? 2 : null,
    overflow: small ? TextOverflow.ellipsis : null,
    style: TextStyle(
      color: small ? pal.muted : pal.text,
      fontSize: small ? 11.5 : 13.5,
      fontWeight: small ? FontWeight.w600 : FontWeight.w600,
    ),
  );

  Widget _table(Pal pal, WTable t) {
    final single = t.cols.length == 1 && !t.rowTotal;

    final children = <Widget>[
      if (t.title != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            lbl('wk.t.${t.key}', t.title!),
            style: TextStyle(
              color: pal.gold,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
    ];

    for (final r in t.rows) {
      if (single) {
        // عمود واحد (N° أو Total): الاسم ثم الخانة في نفس السطر
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(child: _label(pal, lbl('wk.r.${r.key}', r.label))),
              const SizedBox(width: 10),
              SizedBox(width: 88, child: _cell(pal, t.key, r.key, t.cols.first.key)),
            ],
          ),
        ));
      } else {
        // عدة أعمدة: الاسم في سطر، والخانات تحته مع اسم كل عمود
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(pal, lbl('wk.r.${r.key}', r.label)),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final c in t.cols) ...[
                    Expanded(
                      child: Column(
                        children: [
                          _label(pal, lbl('wk.c.${c.key}', c.label), small: true),
                          const SizedBox(height: 4),
                          _cell(pal, t.key, r.key, c.key),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (t.rowTotal)
                    Expanded(
                      child: Column(
                        children: [
                          _label(pal, tr('weekly.total'), small: true),
                          const SizedBox(height: 4),
                          _box(pal, '${widget.report.rowTotal(_s, t, r.key)}',
                              bold: true),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ));
      }
    }

    // سطر Total أسفل الجدول (Work Permit)
    if (t.colTotal) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('weekly.total'),
                style: TextStyle(
                  color: pal.gold,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final c in t.cols) ...[
              const SizedBox(width: 10),
              SizedBox(
                width: 88,
                child: _box(pal, '${widget.report.colTotal(_s, t, c.key)}',
                    bold: true),
              ),
            ],
          ],
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final tables = widget.section.tables;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.editable ? pal.goldBorder : pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tables.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: pal.border),
              ),
            _table(pal, tables[i]),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// القسمان 8 و9 للعرض فقط (المعاينة، أو تقرير مُرسل)
// ============================================================

class EquipmentView extends StatelessWidget {
  final List<Equipment> items;

  const EquipmentView({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.border),
      ),
      child: items.isEmpty
          ? Text(tr('weekly.eq_none'),
          style: TextStyle(color: pal.muted, fontSize: 13.5))
          : Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: pal.border),
              ),
            _pair(pal, tr('weekly.eq_desc'), items[i].description),
            _pair(pal, tr('weekly.eq_date'),
                dmy(items[i].outOfServiceDate)),
            _pair(pal, tr('weekly.eq_remarks'), items[i].remarks),
          ],
        ],
      ),
    );
  }

  Widget _pair(Pal pal, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text.rich(
      TextSpan(
        text: '$k: ',
        style: TextStyle(
          color: pal.muted,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        children: [
          TextSpan(
            text: v,
            style: TextStyle(
              color: pal.text,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}

class ActivitiesView extends StatelessWidget {
  final List<KV> parts;
  final Map<String, String> values;

  const ActivitiesView({super.key, required this.parts, required this.values});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Text(
              lbl('wk.p.${parts[i].key}', parts[i].label),
              style: TextStyle(
                color: pal.gold,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              (values[parts[i].key] ?? '').trim().isEmpty
                  ? '—'
                  : values[parts[i].key]!.trim(),
              style: TextStyle(color: pal.text, fontSize: 13.5, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// الأسماء حسب لغة التطبيق
// العربي من strings.dart (مفاتيح wk.*)، والإنجليزي من نموذج الشركة نفسه
// ============================================================

String lbl(String key, String fallback) {
  final v = tr(key);
  return v == key ? fallback : v;
}

/// اسم القسم برقمه في نموذج الشركة
String sectionTitle(WeeklyReport r, int no) {
  switch (no) {
    case 1:
      return tr('weekly.s1');
    case 3:
      return tr('weekly.s3');
    case 8:
      return tr('weekly.s8');
    case 9:
      return tr('weekly.s9');
    case 10:
      return tr('weekly.s10');
  }
  for (final s in r.sections) {
    if (s.no == no) return lbl('wk.${s.key}', s.title);
  }
  return '$no';
}

/// القسم اليدوي برقمه (2، 4، 5، 6، 7)
WSection? manualSection(WeeklyReport r, int no) {
  for (final s in r.sections) {
    if (s.no == no) return s;
  }
  return null;
}

/// ملخص القسم على بطاقته: النص، وفيه بيانات؟ وناقص إلزامي؟
({String text, bool filled, bool missing}) sectionSummary(WeeklyReport r, int no) {
  num sum(List<AutoRow> rows) => rows.fold<num>(0, (a, x) => a + (x.value ?? 0));
  switch (no) {
    case 1:
      final n = sum(r.auto.incidents) + sum(r.auto.accidents) + sum(r.auto.observations);
      return (text: '${tr('weekly.auto')} · ${fmtNum(n)}', filled: n > 0, missing: false);
    case 3:
      return (text: tr('weekly.auto'), filled: false, missing: false);
    case 8:
      final n = r.equipment.length;
      return (
      text: n == 0 ? tr('weekly.eq_none') : '$n ${tr('weekly.eq_count')}',
      filled: n > 0,
      missing: false,
      );
    case 9:
      final empty = r.activitiesEmpty;
      return (
      text: empty ? tr('weekly.required') : tr('weekly.written'),
      filled: !empty,
      missing: empty && r.editable,
      );
    case 10:
      final n = r.auto.brief.length;
      return (
      text: n == 0
          ? '${tr('weekly.auto')} · ${tr('weekly.no_incidents')}'
          : '${tr('weekly.auto')} · $n ${tr('weekly.incidents_count')}',
      filled: n > 0,
      missing: false,
      );
  }
  final s = manualSection(r, no);
  var cells = 0;
  if (s != null) {
    for (final t in s.tables) {
      for (final row in t.rows) {
        for (final c in t.cols) {
          if (r.value(s.key, t.key, row.key, c.key) > 0) cells++;
        }
      }
    }
  }
  return (
  text: cells == 0 ? tr('weekly.all_zero') : '$cells ${tr('weekly.cells_filled')}',
  filled: cells > 0,
  missing: false,
  );
}

/// بيانات التقرير: الحقل، الفترة، موعد التسليم، وسبب التأخير إن وُجد
class ReportInfoCard extends StatelessWidget {
  final WeeklyReport report;

  const ReportInfoCard({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    Widget row(IconData icon, String k, String v, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color ?? pal.gold, size: 17),
          const SizedBox(width: 8),
          Text('$k: ', style: TextStyle(color: pal.muted, fontSize: 13)),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                color: color ?? pal.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        children: [
          row(Icons.location_on_outlined, tr('weekly.site'), report.siteCode),
          row(Icons.date_range_outlined, tr('weekly.period'),
              '${dmy(report.periodFrom)} – ${dmy(report.periodTo)}'),
          row(Icons.event_outlined, tr('reports.due'), dmy(report.dueDate),
              color: report.isLate ? kErrLine : null),
          if ((report.lateReason ?? '').trim().isNotEmpty)
            row(Icons.notes_rounded, tr('weekly.late_reason'),
                report.lateReason!.trim()),
        ],
      ),
    );
  }
}

/// شريط تنبيه ملوّن
class WBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String? title;
  final String text;

  const WBanner({
    super.key,
    required this.color,
    required this.icon,
    this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      color: color,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  text,
                  style: TextStyle(color: pal.text, fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}