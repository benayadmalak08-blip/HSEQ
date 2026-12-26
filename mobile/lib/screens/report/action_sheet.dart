import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/appearance.dart';
import '../../core/lookups.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import 'case_draft.dart';
import 'form_parts.dart';

/// نافذة إضافة أو تعديل إجراء مقترح (UC-46)
Future<ActionDraft?> showActionSheet(
    BuildContext context, {
      required Lookups lookups,
      ActionDraft? initial,
    }) {
  final pal = Pal.of(context);
  // يُنشأ مرة واحدة هنا، لا داخل builder: النافذة تُعاد رسمها
  // (مثلًا عند ظهور لوحة المفاتيح) ولا يجب أن يضيع ما كُتب
  final action = initial?.copy() ?? ActionDraft();
  return showModalBottomSheet<ActionDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => _ActionSheet(lookups: lookups, action: action),
  );
}

class _ActionSheet extends StatefulWidget {
  final Lookups lookups;
  final ActionDraft action;

  const _ActionSheet({required this.lookups, required this.action});

  @override
  State<_ActionSheet> createState() => _ActionSheetState();
}

class _ActionSheetState extends State<_ActionSheet> {
  final _formKey = GlobalKey<FormState>();

  // نفس الكائن طول عمر النافذة
  late final ActionDraft a = widget.action;

  Future<void> _pickDue(FormFieldState<DateTime> state) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      // تاريخ قديم فات (بلاغ مُرجَع): تفتح على اليوم
      initialDate: (a.dueDate == null ||
          a.dueDate!.isBefore(DateTime(now.year, now.month, now.day)))
          ? now
          : a.dueDate!,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() => a.dueDate = picked);
    state.didChange(picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(a);
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('report.add_action'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),

                // الوصف
                TextInput(
                  label: tr('report.action_desc'),
                  initial: a.description,
                  required: true,
                  maxLines: null,
                  validator: requiredText,
                  onChanged: (v) => a.description = v,
                ),
                const SizedBox(height: 14),

                // النوع: تصحيحي أو وقائي
                FieldLabel(tr('report.action_type'), required: true),
                Row(
                  children: [
                    for (final t in const ['Corrective', 'Preventive']) ...[
                      if (t == 'Preventive') const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceBox(
                          selected: a.type == t,
                          label: tr('action.$t'),
                          icon: t == 'Corrective'
                              ? Icons.build_outlined
                              : Icons.shield_outlined,
                          onTap: () => setState(() => a.type = t),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // الجهة المسؤولة
                PickField(
                  label: tr('report.action_dept'),
                  items: widget.lookups.departments,
                  value: a.departmentId,
                  required: true,
                  onChanged: (v) => setState(() => a.departmentId = v),
                ),
                const SizedBox(height: 14),

                // موعد التنفيذ: اليوم أو بعده
                FormField<DateTime>(
                  initialValue: a.dueDate,
                  validator: (v) => v == null ? tr('common.required') : null,
                  builder: (state) => TapField(
                    label: tr('report.action_due'),
                    value: a.dueDate == null
                        ? tr('report.choose')
                        : DateFormat('yyyy-MM-dd').format(a.dueDate!),
                    icon: Icons.event_outlined,
                    error: state.errorText,
                    onTap: () => _pickDue(state),
                  ),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kBronze,
                      foregroundColor: kBronzeInk,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      tr('common.save'),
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
      ),
    );
  }
}