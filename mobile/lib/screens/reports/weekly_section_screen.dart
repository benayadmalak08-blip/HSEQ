import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../core/weekly_reports.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import 'reports_tab.dart';
import 'weekly_parts.dart';
import 'weekly_report_screen.dart' show autoSections;

/// قسم واحد من التقرير الأسبوعي في شاشة مستقلة.
/// التعديلات تُكتب في التقرير نفسه (في الذاكرة)، والحفظ من شاشة التقرير.
/// ترجع true إذا تغيّر شيء.
class WeeklySectionScreen extends StatefulWidget {
  final WeeklyReport report;
  final int no;

  const WeeklySectionScreen({super.key, required this.report, required this.no});

  @override
  State<WeeklySectionScreen> createState() => _WeeklySectionScreenState();
}

class _WeeklySectionScreenState extends State<WeeklySectionScreen> {
  bool _changed = false;

  WeeklyReport get _r => widget.report;
  bool get _edit => _r.editable && !autoSections.contains(widget.no);

  // القسم 9: خانة لكل جزء
  late final Map<String, TextEditingController> _act = {
    for (final p in _r.activityParts)
      p.key: TextEditingController(text: _r.activities[p.key] ?? ''),
  };

  // القسم 8: خانتا الوصف والملاحظات لكل معدة
  final Map<Equipment, (TextEditingController, TextEditingController)> _eq = {};

  (TextEditingController, TextEditingController) _eqCtrl(Equipment e) =>
      _eq.putIfAbsent(
        e,
            () => (
        TextEditingController(text: e.description),
        TextEditingController(text: e.remarks),
        ),
      );

  @override
  void dispose() {
    for (final c in _act.values) {
      c.dispose();
    }
    for (final p in _eq.values) {
      p.$1.dispose();
      p.$2.dispose();
    }
    super.dispose();
  }

  void _mark() => _changed = true;

  void _close() => Navigator.of(context).pop(_changed);

  // ---------------- القسم 8 ----------------

  void _addEquipment() {
    setState(() {
      _r.equipment.add(Equipment());
      _changed = true;
    });
  }

  void _removeEquipment(Equipment e) {
    final ctrls = _eq.remove(e);
    setState(() {
      _r.equipment.remove(e);
      _changed = true;
    });
    if (ctrls != null) {
      // تُغلق الخانات بعد اختفائها من الشاشة
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ctrls.$1.dispose();
        ctrls.$2.dispose();
      });
    }
  }

  Future<void> _pickDate(Equipment e) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(e.outOfServiceDate) ?? now,
      firstDate: DateTime(2000),
      lastDate: now, // تاريخ خروج المعدة من الخدمة لا يكون في المستقبل
    );
    if (picked == null) return;
    setState(() {
      e.outOfServiceDate = '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
      _changed = true;
    });
  }

  // ---------------- البناء ----------------

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final no = widget.no;
    final auto = autoSections.contains(no);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: pal.bg,
        body: SafeArea(
          child: Column(
            children: [
              // الرأس: رجوع + رقم القسم واسمه
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _close,
                      icon: Icon(Icons.arrow_back_rounded,
                          color: pal.text, size: 24),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            sectionTitle(_r, no),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: TextStyle(
                              color: pal.text,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$no · ${_r.referenceNo}',
                            style: TextStyle(color: pal.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  children: [
                    if (auto)
                      WBanner(
                        color: pal.muted,
                        icon: Icons.lock_outline_rounded,
                        title: tr('weekly.legend_auto'),
                        text: tr('weekly.auto_note'),
                      ),
                    _body(pal, no),
                  ],
                ),
              ),
              // «تم»: يرجع لشاشة التقرير (الحفظ من هناك)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: pal.bg,
                  border: Border(top: BorderSide(color: pal.border)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _close,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kBronze,
                      foregroundColor: kBronzeInk,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      tr('weekly.done_btn'),
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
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

  Widget _body(Pal pal, int no) {
    switch (no) {
      case 1:
        return StatisticsCard(auto: _r.auto);
      case 3:
        return AutoBox(child: AutoRows(rows: _r.auto.environment));
      case 10:
        return BriefCard(rows: _r.auto.brief);
      case 8:
        return _edit ? _equipmentEditor(pal) : EquipmentView(items: _r.equipment);
      case 9:
        return _edit
            ? _activitiesEditor(pal)
            : ActivitiesView(parts: _r.activityParts, values: _r.activities);
    }
    final s = manualSection(_r, no);
    if (s == null) return const SizedBox.shrink();
    return ManualSectionCard(
      report: _r,
      section: s,
      editable: _edit,
      onChanged: _mark,
    );
  }

  Widget _equipmentEditor(Pal pal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_r.equipment.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
            child: Text(
              tr('weekly.eq_none'),
              style: TextStyle(color: pal.muted, fontSize: 13.5),
            ),
          ),
        for (final e in _r.equipment) ...[
          _EquipmentCard(
            key: ObjectKey(e),
            item: e,
            ctrls: _eqCtrl(e),
            onChanged: _mark,
            onPickDate: () => _pickDate(e),
            onDelete: () => _removeEquipment(e),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: _addEquipment,
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(tr('weekly.eq_add')),
          style: OutlinedButton.styleFrom(
            foregroundColor: pal.gold,
            side: BorderSide(color: pal.goldBorder),
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _activitiesEditor(Pal pal) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.goldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${tr('weekly.activities_required')} ${tr('weekly.activities_hint')}',
            style: TextStyle(color: pal.muted, fontSize: 12.5, height: 1.4),
          ),
          for (final p in _r.activityParts) ...[
            const SizedBox(height: 14),
            // الإلزام على القسم كاملًا (جزء واحد على الأقل)، لا على كل جزء
            FieldLabel(lbl('wk.p.${p.key}', p.label)),
            TextField(
              controller: _act[p.key],
              minLines: 4,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              style: TextStyle(color: pal.text, fontSize: 14, height: 1.4),
              cursorColor: pal.gold,
              decoration: fieldDecoration(pal),
              onChanged: (v) {
                _r.activities[p.key] = v;
                _mark();
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// معدة واحدة في القسم 8: الوصف، تاريخ الخروج من الخدمة، الملاحظات
class _EquipmentCard extends StatelessWidget {
  final Equipment item;
  final (TextEditingController, TextEditingController) ctrls;
  final VoidCallback onChanged;
  final VoidCallback onPickDate;
  final VoidCallback onDelete;

  const _EquipmentCard({
    super.key,
    required this.item,
    required this.ctrls,
    required this.onChanged,
    required this.onPickDate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.goldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IconButton(
              onPressed: onDelete,
              tooltip: tr('common.delete'),
              icon: const Icon(Icons.delete_outline_rounded,
                  color: kErrLine, size: 21),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FieldLabel(tr('weekly.eq_desc'), required: true),
                TextField(
                  controller: ctrls.$1,
                  maxLength: 255,
                  style: TextStyle(color: pal.text, fontSize: 14),
                  cursorColor: pal.gold,
                  decoration: fieldDecoration(pal),
                  onChanged: (v) {
                    item.description = v;
                    onChanged();
                  },
                ),
                const SizedBox(height: 4),
                FieldLabel(tr('weekly.eq_date'), required: true),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onPickDate,
                  child: InputDecorator(
                    decoration: fieldDecoration(pal),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.outOfServiceDate.isEmpty
                                ? '—'
                                : dmy(item.outOfServiceDate),
                            style: TextStyle(color: pal.text, fontSize: 14),
                          ),
                        ),
                        Icon(Icons.calendar_today_outlined,
                            color: pal.gold, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FieldLabel(tr('weekly.eq_remarks'), required: true),
                TextField(
                  controller: ctrls.$2,
                  minLines: 2,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  style: TextStyle(color: pal.text, fontSize: 14, height: 1.4),
                  cursorColor: pal.gold,
                  decoration: fieldDecoration(pal),
                  onChanged: (v) {
                    item.remarks = v;
                    onChanged();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}