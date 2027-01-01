import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';

/// قطع مشتركة لشاشات الجودة

String qDate(DateTime? d) => d == null ? '—' : DateFormat('dd/MM/yyyy').format(d);

/// مجالات التدقيق كما في ملفات الشركة (HSE Management Data / Export_HSEman)
const qDisciplines = ['Safety', 'Health', 'Environment', 'ProcessSafety', 'Quality', 'Integrated'];

/// تصنيف حالة عدم المطابقة (سجل الشركة MOG-HSEQ-F-122)
const qClassifications = ['Major', 'Minor', 'Observation'];

const qOrange = Color(0xFFE8893A);
const qRed = Color(0xFFE5484D);
const qGreen = Color(0xFF34C17B);

/// لون المرحلة: مُرجَع برتقالي، تنفيذ ذهبي، مغلق أخضر، والباقي رمادي
Color qStageColor(Pal pal, String stage) => switch (stage) {
      'SiteCoordinator' => qOrange,
      'InExecution' => pal.gold,
      'Closed' => qGreen,
      _ => pal.muted,
    };

/// خانة نص باقتراحات: يكتب ويطلعله اللي انكتب قبل في الحقل، ويختار منه
/// أو يكمّل كتابة قيمة جديدة (تظهر للي بعده في القائمة)
class SuggestField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final List<String> options;
  final int maxLength;

  const SuggestField({
    super.key,
    required this.label,
    required this.controller,
    required this.options,
    this.maxLength = 255,
  });

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(widget.label),
        RawAutocomplete<String>(
          textEditingController: widget.controller,
          focusNode: _focus,
          optionsBuilder: (v) {
            final q = v.text.trim().toLowerCase();
            final all = widget.options;
            if (q.isEmpty) return all.take(8);
            // يبدا بالمكتوب أول، بعدين اللي فيه المكتوب، وبدون القيمة نفسها لو مكتوبة كاملة
            final starts = all.where((o) => o.toLowerCase().startsWith(q) && o.toLowerCase() != q);
            final contains = all.where((o) => !o.toLowerCase().startsWith(q) && o.toLowerCase().contains(q));
            return [...starts, ...contains].take(8);
          },
          fieldViewBuilder: (context, controller, focus, onSubmit) => TextFormField(
            controller: controller,
            focusNode: focus,
            maxLength: widget.maxLength,
            textDirection: TextDirection.ltr,
            style: TextStyle(color: pal.text, fontSize: 14.5),
            cursorColor: kBronze,
            decoration: fieldDecoration(pal).copyWith(
              suffixIcon: widget.options.isEmpty
                  ? null
                  : Icon(Icons.arrow_drop_down_rounded, color: pal.muted),
            ),
            onFieldSubmitted: (_) => onSubmit(),
          ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: AlignmentDirectional.topStart,
            child: Material(
              color: pal.dark ? const Color(0xFF1C1D22) : Colors.white,
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: 240,
                  maxWidth: MediaQuery.of(context).size.width - 32,
                ),
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  children: [
                    for (final o in options)
                      InkWell(
                        onTap: () => onSelected(o),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          child: Row(
                            children: [
                              Icon(Icons.history_rounded, color: pal.muted, size: 17),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(o,
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(color: pal.text, fontSize: 14)),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// شارة التصنيف: Major أحمر، Minor برتقالي، Observation ذهبي
class ClassTag extends StatelessWidget {
  final String? value;

  const ClassTag(this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    if (value == null) return const SizedBox.shrink();
    final pal = Pal.of(context);
    final c = switch (value) {
      'Major' => qRed,
      'Minor' => qOrange,
      _ => pal.gold,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Text(
        tr('qa.class.$value'),
        style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// شارة المرحلة
class StageTag extends StatelessWidget {
  final String stage;
  final bool late;

  const StageTag(this.stage, {super.key, this.late = false});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final color = late ? qRed : qStageColor(pal, stage);
    final text = late ? '${tr('qa.stage.$stage')} · ${tr('qa.late')}' : tr('qa.stage.$stage');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class QTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const QTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, top: 18, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: pal.text, fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class QCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;

  const QCard({super.key, required this.child, this.onTap, this.borderColor});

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
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor ?? pal.border),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// قسم: عنوان + أسطر «الاسم / القيمة» (السطر الفارغ لا يظهر)
class QSection extends StatelessWidget {
  final String title;
  final List<(String, String?)> rows;

  const QSection({super.key, required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final shown = rows.where((r) => (r.$2 ?? '').trim().isNotEmpty).toList();
    if (shown.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QTitle(title),
        QCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Divider(height: 1, color: pal.border),
                  ),
                Text(
                  shown[i].$1,
                  style: TextStyle(color: pal.muted, fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  shown[i].$2!,
                  style: TextStyle(color: pal.text, fontSize: 14, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// شريط تنبيه (سبب الإرجاع، التأخير، بانتظار الإقفال)
class QBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String? text;

  const QBanner({super.key, required this.color, required this.icon, required this.title, this.text});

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
                Text(title, style: TextStyle(color: color, fontSize: 13.5, fontWeight: FontWeight.w800)),
                if ((text ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(text!, style: TextStyle(color: pal.text, fontSize: 13, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// زر أسفل الشاشة (تصحيح وإعادة إرسال، إقفال الإجراء)
class QBottomButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const QBottomButton({super.key, required this.label, required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: pal.bg,
        border: Border(top: BorderSide(color: pal.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 20),
            label: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            style: ElevatedButton.styleFrom(
              backgroundColor: kBronze,
              foregroundColor: kBronzeInk,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ),
    );
  }
}

/// رأس الشاشة: رجوع + عنوان + سطر صغير ذهبي
class QHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const QHeader({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.arrow_back_rounded, color: pal.text, size: 24),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.text, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 0.3),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: pal.gold, fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

void qSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}