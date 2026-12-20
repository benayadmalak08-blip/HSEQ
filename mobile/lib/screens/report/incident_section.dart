import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../../core/appearance.dart';
import '../../core/lookups.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import 'case_draft.dart';
import 'form_parts.dart';

/// تفاصيل الحادث (FR-17، UC-07 خطوة 3–5، كينونة Incident Details):
/// يسأل عن النوع والمصاب والإيقاف، ثم يطلب تفاصيل الإجابات فقط.
/// القوائم من الخادم (config/hseq_lists.php) حتى تطابق قيمه حرفيًا.
class IncidentSection extends StatelessWidget {
  final IncidentDraft incident;
  final Lookups lookups;
  final VoidCallback onChanged;

  const IncidentSection({
    super.key,
    required this.incident,
    required this.lookups,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final i = incident;
    List<String> list(String key) => lookups.list(key);
    void set(VoidCallback f) {
      f();
      onChanged();
    }

    final injury = i.harmType == 'Injury';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------- 1. نوع الحادث ----------
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Pick(
                label: tr('inc.type'),
                items: list('incident_types'),
                value: i.incidentType,
                onChanged: (v) => set(() => i.incidentType = v),
              ),
              _Reveal(
                show: i.incidentType == 'Oil leak',
                child: _Num(
                  label: tr('inc.qty_bbl'),
                  unit: tr('inc.u_bbl'),
                  value: i.qtyBbl,
                  onChanged: (v) => i.qtyBbl = v,
                ),
              ),
              _Reveal(
                show: i.incidentType == 'Environmental incident',
                child: _Pick(
                  label: tr('inc.spilled'),
                  items: list('spilled_materials'),
                  value: i.spilledMaterial,
                  onChanged: (v) => set(() => i.spilledMaterial = v),
                ),
              ),
              _Reveal(
                show: i.incidentType == 'Gas leak',
                child: _Num(
                  label: tr('inc.gas_qty'),
                  unit: tr('inc.u_mmscf'),
                  value: i.gasMmscf,
                  onChanged: (v) => i.gasMmscf = v,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 2. المصاب ----------
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Choice(
                label: tr('inc.harm_q'),
                value: i.harmType,
                options: [
                  ('None', tr('inc.harm.None'), Icons.check_circle_outline),
                  ('Injury', tr('inc.harm.Injury'),
                  Icons.personal_injury_outlined),
                  ('OccupationalIllness', tr('inc.harm.OccupationalIllness'),
                  Icons.sick_outlined),
                ],
                onChanged: (v) => set(() {
                  if (i.harmType == v) return;
                  i.harmType = v;
                  // القوائم تختلف بين الإصابة والمرض
                  i.injuredCategory = null;
                  i.gradeOrClass = null;
                  i.injuryKind = null;
                  i.lostDays = null;
                }),
              ),
              _Reveal(
                show: i.harmed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Pick(
                      label: tr('inc.injured_cat'),
                      items: list('injured_categories'),
                      value: i.injuredCategory,
                      onChanged: (v) => set(() => i.injuredCategory = v),
                    ),
                    const SizedBox(height: 14),
                    _Pick(
                      label: tr(injury ? 'inc.grade' : 'inc.illness_class'),
                      items: list(injury ? 'injury_grades' : 'illness_classes'),
                      value: i.gradeOrClass,
                      onChanged: (v) => set(() {
                        i.gradeOrClass = v;
                        if (!i.needsDays) i.lostDays = null;
                      }),
                    ),
                    if (i.isUrgent) const _UrgentNote(),
                    const SizedBox(height: 14),
                    _Pick(
                      label:
                      tr(injury ? 'inc.injury_kind' : 'inc.illness_kind'),
                      items: list(injury ? 'injury_kinds' : 'illness_kinds'),
                      value: i.injuryKind,
                      onChanged: (v) => set(() => i.injuryKind = v),
                    ),
                    _Reveal(
                      show: i.needsDays,
                      child: _Num(
                        label: tr('inc.lost_days'),
                        unit: tr('inc.u_days'),
                        value: i.lostDays?.toDouble(),
                        integer: true,
                        onChanged: (v) => i.lostDays = v?.toInt(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 3. الإيقاف ----------
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Choice(
                label: tr('inc.shutdown_q'),
                value: i.causedShutdown == null
                    ? null
                    : (i.causedShutdown! ? 'yes' : 'no'),
                options: [
                  ('no', tr('inc.no'), Icons.play_circle_outline),
                  ('yes', tr('common.yes'), Icons.power_settings_new_rounded),
                ],
                onChanged: (v) => set(() => i.causedShutdown = v == 'yes'),
              ),
              _Reveal(
                show: i.causedShutdown == true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextInput(
                      label: tr('inc.shutdown_type'),
                      initial: i.shutdownType,
                      required: true,
                      maxLength: 100,
                      validator: requiredText,
                      onChanged: (v) => i.shutdownType = v,
                    ),
                    const SizedBox(height: 6),
                    _Num(
                      label: tr('inc.shutdown_hours'),
                      unit: tr('inc.u_hours'),
                      value: i.shutdownHours,
                      onChanged: (v) => i.shutdownHours = v,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 4. السبب ----------
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Pick(
                label: tr('inc.function'),
                items: list('functions'),
                value: i.function,
                onChanged: (v) => set(() => i.function = v),
              ),
              const SizedBox(height: 14),
              _Pick(
                label: tr('inc.immediate_cause'),
                items: list('immediate_causes'),
                value: i.immediateCause,
                onChanged: (v) => set(() => i.immediateCause = v),
              ),
              const SizedBox(height: 14),
              TextInput(
                label: tr('inc.cause_expl'),
                initial: i.causeExplanation,
                maxLines: null,
                onChanged: (v) => i.causeExplanation = v,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================
// قطع صغيرة
// ============================================================

/// يظهر الحقل ويختفي بحركة (المخفي لا يُتحقق منه)
class _Reveal extends StatelessWidget {
  final bool show;
  final Widget child;

  const _Reveal({required this.show, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: show
          ? Padding(padding: const EdgeInsets.only(top: 14), child: child)
          : const SizedBox(width: double.infinity),
    );
  }
}

/// اختيار من قائمة: يفتح ورقة من تحت (أنسب للقوائم الطويلة)
class _Pick extends StatelessWidget {
  final String label;
  final List<String> items;
  final String? value;
  final ValueChanged<String> onChanged;

  const _Pick({
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  Future<String?> _sheet(BuildContext context) {
    final pal = Pal.of(context);
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.7,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: pal.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Text(
                  label,
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    tr('inc.list_missing'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: pal.muted, fontSize: 13),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final it in items)
                        ListTile(
                          title: Text(
                            it,
                            style: TextStyle(
                              color: pal.text,
                              fontSize: 14,
                              fontWeight: it == value
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                          trailing: it == value
                              ? Icon(Icons.check_rounded, color: pal.gold)
                              : null,
                          onTap: () => Navigator.pop(ctx, it),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return FormField<String>(
      key: ValueKey('$label|$value'),
      initialValue: value,
      validator: (_) => value == null ? tr('common.required') : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label, required: true),
          Material(
            color: pal.dark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFF7F8FA),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final v = await _sheet(context);
                if (v != null) {
                  onChanged(v);
                  state.didChange(v);
                }
              },
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: state.hasError ? kErrLine : pal.border,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value ?? tr('report.choose'),
                        style: TextStyle(
                          color: value == null ? pal.muted : pal.text,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, color: pal.muted),
                  ],
                ),
              ),
            ),
          ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.errorText!,
                style: const TextStyle(color: kErr, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

/// سؤال بخيارات قليلة (مربعات)
class _Choice extends StatelessWidget {
  final String label;
  final String? value;
  final List<(String, String, IconData)> options;
  final ValueChanged<String> onChanged;

  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      key: ValueKey('$label|$value'),
      initialValue: value,
      validator: (_) => value == null ? tr('common.required') : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label, required: true),
          Row(
            children: [
              for (var k = 0; k < options.length; k++) ...[
                if (k > 0) const SizedBox(width: 8),
                Expanded(
                  child: ChoiceBox(
                    selected: value == options[k].$1,
                    label: options[k].$2,
                    icon: options[k].$3,
                    onTap: () {
                      onChanged(options[k].$1);
                      state.didChange(options[k].$1);
                    },
                  ),
                ),
              ],
            ],
          ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.errorText!,
                style: const TextStyle(color: kErr, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

/// رقم (كمية، ساعات، أيام)
class _Num extends StatelessWidget {
  final String label;
  final String unit;
  final double? value;
  final bool integer;
  final ValueChanged<double?> onChanged;

  const _Num({
    required this.label,
    required this.unit,
    required this.value,
    required this.onChanged,
    this.integer = false,
  });

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, required: true),
        TextFormField(
          initialValue: value == null ? '' : _fmt(value!),
          keyboardType: TextInputType.numberWithOptions(decimal: !integer),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
                RegExp(integer ? r'[0-9]' : r'[0-9.]')),
          ],
          style: TextStyle(color: pal.text, fontSize: 14),
          decoration: InputDecoration(
            suffixText: unit,
            suffixStyle: TextStyle(color: pal.muted, fontSize: 13),
            filled: true,
            fillColor: pal.dark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFF7F8FA),
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: border(pal.border),
            enabledBorder: border(pal.border),
            focusedBorder: border(pal.gold),
            errorBorder: border(kErrLine),
            focusedErrorBorder: border(kErrLine),
          ),
          validator: (s) {
            if (s == null || s.trim().isEmpty) return tr('common.required');
            final v = double.tryParse(s);
            if (v == null || v < 0) return tr('inc.number_invalid');
            return null;
          },
          onChanged: (s) => onChanged(double.tryParse(s)),
        ),
      ],
    );
  }
}

/// LTI أو وفاة: يصل تنبيه عاجل للمراقب ومدير الإدارة (FR-21)
class _UrgentNote extends StatelessWidget {
  const _UrgentNote();

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kErrLine.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kErrLine.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: kErr, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('inc.urgent_note'),
              style: TextStyle(color: pal.text, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}