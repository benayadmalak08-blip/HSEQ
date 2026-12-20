import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import 'new_case_screen.dart';

/// الأنواع الأربعة (نفس رموز case_types في الخادم) وأيقوناتها
const kCaseTypes = <(String, IconData)>[
  ('UA', Icons.directions_walk_rounded),
  ('UC', Icons.warning_amber_rounded),
  ('NM', Icons.report_problem_outlined),
  ('INC', Icons.personal_injury_outlined),
];

IconData caseTypeIcon(String code) =>
    kCaseTypes.firstWhere((t) => t.$1 == code, orElse: () => kCaseTypes.first).$2;

/// يفتح النموذج: بالنوع مباشرة، أو بعد اختياره من النافذة (FR-12)
Future<void> startNewCase(BuildContext context, [String? type]) async {
  final code = type ?? await showCaseTypeSheet(context);
  if (code == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => NewCaseScreen(type: code)),
  );
}

/// نافذة صغيرة من تحت: اختر نوع البلاغ
Future<String?> showCaseTypeSheet(BuildContext context) {
  final pal = Pal.of(context);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) {
      final p = Pal.of(ctx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('report.pick_type'),
                style: TextStyle(
                  color: p.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              for (final t in kCaseTypes) ...[
                _TypeRow(
                  icon: t.$2,
                  label: tr('type.${t.$1}'),
                  onTap: () => Navigator.pop(ctx, t.$1),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _TypeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TypeRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Material(
      color: pal.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: pal.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
                ),
                child: Icon(icon, color: pal.gold, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, color: pal.muted, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}