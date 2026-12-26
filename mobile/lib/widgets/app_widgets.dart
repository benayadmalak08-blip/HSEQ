import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/appearance.dart';
import '../core/ui.dart';
import '../l10n/strings.dart';
import '../core/notifications.dart';
import '../screens/more/notifications_screen.dart';
import '../core/ui.dart';


/// قطع مشتركة لكل الشاشات الداخلية: البطاقة، الدائرة، رأس الصفحة، الجرس،
/// عنوان القسم، رسالة «قيد الإنشاء»، وخيار النوافذ الصغيرة.

/// بطاقة حسب المظهر (زجاجية في الداكن، بيضاء في الفاتح)
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool goldEdge;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.goldEdge = false,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: goldEdge ? pal.goldBorder : pal.border),
        boxShadow: pal.dark
            ? null
            : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// دائرة بالحرف الأول وحلقة ذهبية
class AppAvatar extends StatelessWidget {
  final String name;
  final double size;

  const AppAvatar(this.name, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [kBronzeHi, kBronzeLo]),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pal.dark ? const Color(0xFF15161A) : Colors.white,
        ),
        alignment: Alignment.center,
        child: Text(
          name.isNotEmpty ? name.characters.first : '?',
          style: TextStyle(
            color: pal.gold,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// عنوان الصفحة في الوسط مع جرس الإشعارات
class PageHeader extends StatelessWidget {
  final String title;

  const PageHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          const SizedBox(width: 48),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: pal.text,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const BellButton(),
        ],
      ),
    );
  }
}

/// الجرس: عدد غير المقروء، والضغط يفتح الإشعارات (FR-82)
class BellButton extends StatefulWidget {
  const BellButton({super.key});

  @override
  State<BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<BellButton> {
  @override
  void initState() {
    super.initState();
    Notifications.instance.loadCount();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return ListenableBuilder(
      listenable: Notifications.instance,
      builder: (context, _) {
        final n = Notifications.instance.unread;
        return IconButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
          icon: Badge(
            isLabelVisible: n > 0,
            label: Text(n > 99 ? '99+' : '$n'),
            backgroundColor: kErrLine,
            child: Icon(Icons.notifications_none_rounded,
                color: pal.text, size: 26),
          ),
        );
      },
    );
  }
}

void showSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(tr('common.soon'))));
}

/// عنوان قسم صغير
class SectionTitle extends StatelessWidget {
  final String text;

  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10, top: 22),
      child: Text(
        text,
        style: TextStyle(
          color: pal.text,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// خيار في النوافذ الصغيرة (المظهر واللغة)
Widget sheetOption({
  required BuildContext context,
  required bool selected,
  required String label,
  required Widget leading,
  required Future<void> Function() onSelect,
}) {
  final pal = Pal.of(context);
  return InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () async {
      HapticFeedback.selectionClick();
      await onSelect();
      if (context.mounted) Navigator.of(context).pop();
    },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? kBronze : pal.border,
          width: selected ? 1.6 : 1,
        ),
        color: selected ? kBronze.withValues(alpha: 0.06) : Colors.transparent,
      ),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 14),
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
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: selected ? 1 : 0,
            child: Icon(Icons.check_circle_rounded, color: pal.gold),
          ),
        ],
      ),
    ),
  );
}