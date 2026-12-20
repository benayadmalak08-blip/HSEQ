import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';

/// مستوى الخطورة حسب الملحق (أ): منخفض 1–4، متوسط 5–10، عالٍ 12–25
String riskLevel(int score) =>
    score <= 4 ? 'Low' : (score <= 10 ? 'Medium' : 'High');

Color riskColor(String level) => switch (level) {
  'Low' => const Color(0xFF34C17B),
  'Medium' => const Color(0xFFE0A030),
  _ => kErrLine,
};

/// مصفوفة الخطورة 5×5 (الجدول أ-2): الصفوف الشدة 5←1، الأعمدة الاحتمالية 1←5
class RiskMatrix extends StatelessWidget {
  final int? likelihood;
  final int? severity;
  final String? error;
  final void Function(int likelihood, int severity) onPick;

  const RiskMatrix({
    super.key,
    required this.likelihood,
    required this.severity,
    required this.onPick,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final picked = likelihood != null && severity != null;

    Widget axis(String t) => Center(
      child: Text(
        t,
        style: TextStyle(
          color: pal.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('report.risk_pick'),
          style: TextStyle(color: pal.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 10),

        // رأس الأعمدة: الاحتمالية 1..5
        Row(
          children: [
            const SizedBox(width: 30),
            for (var l = 1; l <= 5; l++) Expanded(child: axis('$l')),
          ],
        ),
        const SizedBox(height: 4),

        // الصفوف: الشدة 5..1
        for (var s = 5; s >= 1; s--)
          Row(
            children: [
              SizedBox(width: 30, child: axis('$s')),
              for (var l = 1; l <= 5; l++)
                Expanded(
                  child: _Cell(
                    score: l * s,
                    selected: l == likelihood && s == severity,
                    onTap: () => onPick(l, s),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 6),
        Text(
          tr('report.matrix_axes'),
          textAlign: TextAlign.center,
          style: TextStyle(color: pal.muted, fontSize: 11.5),
        ),

        // الاختيار وشرحه من الجدول أ-1
        if (picked) ...[
          const SizedBox(height: 14),
          _Explain(
            label: tr('report.likelihood'),
            value: likelihood!,
            text: tr('lik.$likelihood'),
          ),
          const SizedBox(height: 6),
          _Explain(
            label: tr('report.severity'),
            value: severity!,
            text: tr('sev.$severity'),
          ),
          const SizedBox(height: 12),
          _Result(score: likelihood! * severity!),
        ],

        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!, style: const TextStyle(color: kErr, fontSize: 12)),
        ],
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  final int score;
  final bool selected;
  final VoidCallback onTap;

  const _Cell({
    required this.score,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final c = riskColor(riskLevel(score));
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c : c.withValues(alpha: pal.dark ? 0.16 : 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? pal.text : Colors.transparent,
              width: 2,
            ),
          ),
          child: Text(
            '$score',
            style: TextStyle(
              color: selected ? Colors.white : pal.text,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _Explain extends StatelessWidget {
  final String label;
  final int value;
  final String text;

  const _Explain({
    required this.label,
    required this.value,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label $value: ',
            style: TextStyle(
              color: pal.text,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(
            text: text,
            style: TextStyle(color: pal.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final int score;

  const _Result({required this.score});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final level = riskLevel(score);
    final c = riskColor(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, color: c, size: 20),
          const SizedBox(width: 8),
          Text(
            tr('report.risk_level'),
            style: TextStyle(color: pal.text, fontSize: 13.5),
          ),
          const Spacer(),
          Text(
            '$score · ${tr('risk.$level')}',
            style: TextStyle(
              color: c,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}