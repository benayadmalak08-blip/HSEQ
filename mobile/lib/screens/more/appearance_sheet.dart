import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';

/// نافذة المظهر الصغيرة: فاتح، داكن، حسب الهاتف.
String modeLabel(ThemeMode m) => switch (m) {
  ThemeMode.light => tr('more.light'),
  ThemeMode.system => tr('more.system'),
  _ => tr('more.dark'),
};

/// نافذة المظهر الصغيرة من تحت (مثل آيفون): ثلاث خيارات بمعاينة صغيرة
void showAppearanceSheet(BuildContext context) {
  final pal = Pal.of(context);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => const _AppearanceSheet(),
  );
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final ap = AppAppearance.instance;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('more.appearance'),
              style: TextStyle(
                color: pal.text,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            sheetOption(
              context: context,
              selected: ap.mode == ThemeMode.light,
              label: tr('more.light'),
              leading: const _MiniPhone(dark: false),
              onSelect: () => ap.set(ThemeMode.light),
            ),
            const SizedBox(height: 10),
            sheetOption(
              context: context,
              selected: ap.mode == ThemeMode.dark,
              label: tr('more.dark'),
              leading: const _MiniPhone(dark: true),
              onSelect: () => ap.set(ThemeMode.dark),
            ),
            const SizedBox(height: 10),
            sheetOption(
              context: context,
              selected: ap.mode == ThemeMode.system,
              label: tr('more.system'),
              leading: const _MiniPhone.split(),
              onSelect: () => ap.set(ThemeMode.system),
            ),
          ],
        ),
      ),
    );
  }
}

/// هاتف صغير يوضّح المظهر (نصفه فاتح ونصفه داكن لـ«حسب الهاتف»)
class _MiniPhone extends StatelessWidget {
  final bool dark;
  final bool split;

  const _MiniPhone({required this.dark}) : split = false;
  const _MiniPhone.split()
      : dark = false,
        split = true;

  Widget _face(bool d) => Container(
    color: d ? const Color(0xFF111215) : const Color(0xFFF4F5F7),
    padding: const EdgeInsets.all(4),
    child: Column(
      children: [
        Container(
          height: 9,
          decoration: BoxDecoration(
            color: d ? const Color(0xFF1C1D21) : Colors.white,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 9,
          decoration: BoxDecoration(
            color: kBronze,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 9,
          decoration: BoxDecoration(
            color: d ? const Color(0xFF2A2B30) : const Color(0xFFE5E7EB),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x33888888)),
      ),
      clipBehavior: Clip.antiAlias,
      child: split
          ? Row(
        children: [
          Expanded(child: _face(false)),
          Expanded(child: _face(true)),
        ],
      )
          : _face(dark),
    );
  }
}