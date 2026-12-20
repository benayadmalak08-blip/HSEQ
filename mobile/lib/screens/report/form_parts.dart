import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/lookups.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';

/// قطع النموذج المشتركة: اسم الحقل، الخانة، الاقتراحات، الاختيار، الضغط.

String? requiredText(String? v) =>
    (v == null || v.trim().isEmpty) ? tr('common.required') : null;

/// اسم الحقل، ونجمة حمراء للإلزامي
class FieldLabel extends StatelessWidget {
  final String text;
  final bool required;

  const FieldLabel(this.text, {super.key, this.required = false});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, bottom: 7),
      child: Text.rich(
        TextSpan(
          text: text,
          style: TextStyle(
            color: pal.text,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: kErrLine),
              ),
          ],
        ),
      ),
    );
  }
}

/// شكل الخانة حسب المظهر
InputDecoration fieldDecoration(Pal pal, {String? error}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    errorText: error,
    isDense: true,
    filled: true,
    fillColor: pal.dark
        ? Colors.white.withValues(alpha: 0.04)
        : const Color(0xFFF7F8FA),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(pal.border),
    enabledBorder: border(pal.border),
    focusedBorder: border(pal.gold, 1.4),
    errorBorder: border(kErrLine),
    focusedErrorBorder: border(kErrLine, 1.4),
    errorStyle: const TextStyle(color: kErr, fontSize: 12),
    counterStyle: TextStyle(color: pal.muted, fontSize: 11),
  );
}

/// خانة نص مع اسمها. maxLines: null = تكبر مع الكتابة
class TextInput extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? initial;
  final bool required;
  final int? maxLines;
  final int? maxLength;
  final String? Function(String?)? validator;
  final ValueChanged<String> onChanged;

  const TextInput({
    super.key,
    required this.label,
    required this.onChanged,
    this.controller,
    this.initial,
    this.required = false,
    this.maxLines = 1,
    this.maxLength,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final multi = maxLines != 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, required: required),
        TextFormField(
          controller: controller,
          initialValue: controller == null ? initial : null,
          minLines: 1,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: multi ? TextInputType.multiline : TextInputType.text,
          textInputAction:
          multi ? TextInputAction.newline : TextInputAction.next,
          style: TextStyle(color: pal.text, fontSize: 14.5, height: 1.35),
          cursorColor: pal.gold,
          decoration: fieldDecoration(pal),
          validator: validator,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// اقتراحات صغيرة تحت الخانة (مواقع سابقة، «لا يوجد»)
class SuggestionChips extends StatelessWidget {
  final List<String> items;
  final ValueChanged<String> onTap;

  const SuggestionChips({super.key, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final s in items)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onTap(s),
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: pal.goldBorder),
                  color: kBronze.withValues(alpha: pal.dark ? 0.06 : 0.05),
                ),
                child: Text(
                  s,
                  style: TextStyle(
                    color: pal.gold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// خيار واحد من مجموعة (المجال، نوع الإجراء)
class ChoiceBox extends StatelessWidget {
  final bool selected;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const ChoiceBox({
    super.key,
    required this.selected,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? pal.gold : pal.border,
            width: selected ? 1.5 : 1,
          ),
          color: selected
              ? kBronze.withValues(alpha: pal.dark ? 0.10 : 0.08)
              : Colors.transparent,
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? pal.gold : pal.muted, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? pal.text : pal.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// خانة تنضغط (التاريخ، الوقت، الموعد)
class TapField extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final String? error;

  const TapField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, required: true),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: InputDecorator(
            decoration: fieldDecoration(pal, error: error),
            child: Row(
              children: [
                Icon(icon, color: pal.gold, size: 18),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// اختيار من قائمة (القاعدة الذهبية، الجهة المسؤولة)
class PickField extends StatelessWidget {
  final String label;
  final List<LookupItem> items;
  final int? value;
  final bool required;

  /// لو موجود: أول خيار في القائمة «بدون» (للحقل الاختياري)
  final String? noneLabel;
  final ValueChanged<int?> onChanged;

  const PickField({
    super.key,
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
    this.required = false,
    this.noneLabel,
  });

  String? nameOf(int? id) {
    for (final i in items) {
      if (i.id == id) return i.name;
    }
    return null;
  }

  Future<void> _open(BuildContext context, FormFieldState<int> state) async {
    final pal = Pal.of(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        final p = Pal.of(ctx);
        Widget row(int id, String name, bool selected) => ListTile(
          onTap: () => Navigator.pop(ctx, id),
          title: Text(
            name,
            style: TextStyle(
              color: id == 0 ? p.muted : p.text,
              fontSize: 15,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          trailing: selected
              ? Icon(Icons.check_circle_rounded, color: p.gold)
              : null,
        );

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      // 0 = «بدون» (القوائم تبدأ أرقامها من 1)
                      if (noneLabel != null) row(0, noneLabel!, value == null),
                      for (final i in items) row(i.id, i.name, i.id == value),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null) return;
    final v = picked == 0 ? null : picked;
    state.didChange(v);
    onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return FormField<int>(
      initialValue: value,
      validator: required
          ? (v) => v == null ? tr('common.required') : null
          : null,
      builder: (state) {
        final name = nameOf(state.value);
        final shown =
            name ?? (noneLabel != null ? noneLabel! : tr('report.choose'));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(label, required: required),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _open(context, state),
              child: InputDecorator(
                decoration: fieldDecoration(pal, error: state.errorText)
                    .copyWith(
                  suffixIcon: Icon(Icons.keyboard_arrow_down_rounded,
                      color: pal.muted),
                ),
                child: Text(
                  shown,
                  style: TextStyle(
                    color: name != null ? pal.text : pal.muted,
                    fontSize: 14.5,
                    fontWeight:
                    name != null ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}