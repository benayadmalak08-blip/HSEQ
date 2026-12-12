import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/auth.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../change_password_screen.dart';
import 'appearance_sheet.dart';

/// المزيد: بطاقة الحساب، اللغة، المظهر، تغيير كلمة المرور، الخروج.
class MoreTab extends StatelessWidget {
  const MoreTab({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final pal = Pal.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pal.goldBorder),
        ),
        content: Text(
          tr('more.logout_confirm'),
          style: TextStyle(color: pal.text, fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: pal.muted),
            child: Text(tr('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: kErrLine),
            child: Text(
              tr('more.logout'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await Auth.instance.logout();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final user = Auth.instance.user!;
    final lang = AppLang.instance;
    final bottom = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(tr('nav.more')),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(18, 4, 18, 110 + bottom),
              children: [
                // ---------- الحساب ----------
                const SizedBox(height: 10),
                _ProfilePill(user: user),
                const SizedBox(height: 18),

                // ---------- الإعدادات ----------
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      // اللغة: نفس أسلوب المظهر، نافذة صغيرة من تحت
                      _Row(
                        icon: Icons.language,
                        title: tr('more.language'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              lang.isArabic ? 'العربية' : 'English',
                              style: TextStyle(color: pal.muted, fontSize: 13),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.chevron_right, color: pal.gold),
                          ],
                        ),
                        onTap: () => _showLanguageSheet(context),
                      ),
                      Divider(height: 1, color: pal.border),
                      // المظهر: يفتح نافذة صغيرة من تحت
                      ListenableBuilder(
                        listenable: AppAppearance.instance,
                        builder: (context, _) => _Row(
                          icon: Icons.contrast_rounded,
                          title: tr('more.appearance'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                modeLabel(AppAppearance.instance.mode),
                                style:
                                TextStyle(color: pal.muted, fontSize: 13),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right, color: pal.gold),
                            ],
                          ),
                          onTap: () => showAppearanceSheet(context),
                        ),
                      ),
                      Divider(height: 1, color: pal.border),
                      // تغيير كلمة المرور
                      _Row(
                        icon: Icons.key_outlined,
                        title: tr('more.change_password'),
                        trailing: Icon(Icons.chevron_right, color: pal.gold),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ChangePasswordScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ---------- الخروج ----------
                Material(
                  color: kErrLine.withValues(alpha: pal.dark ? 0.10 : 0.06),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _confirmLogout(context),
                    child: Container(
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: kErrLine.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.logout, color: kErr, size: 22),
                          const SizedBox(width: 10),
                          Text(
                            tr('more.logout'),
                            style: const TextStyle(
                              color: kErr,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'HSEQ · MOBILE',
                    style: TextStyle(
                      color: pal.muted.withValues(alpha: 0.7),
                      fontSize: 10.5,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// سطر إعداد: أيقونة ذهبية + عنوان + عنصر في النهاية
class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  const _Row({
    required this.icon,
    required this.title,
    required this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: pal.gold, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: pal.text,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// بطاقة الحساب: الدائرة طالعة من فوق البطاقة في النص،
/// وخلفية البطاقة توهّج ذهبي خفيف نازل من تحت الدائرة.
class _ProfilePill extends StatelessWidget {
  final AppUser user;

  const _ProfilePill({required this.user});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    const avatar = 80.0;
    const green = Color(0xFF34C17B);

    // شارة صغيرة (الحقل والرقم، نشط)
    Widget chip(Widget child, Color bg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );

    return Padding(
      // مساحة فوق البطاقة لنص الدائرة الطالع
      padding: const EdgeInsets.only(top: avatar / 2),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // البطاقة
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, avatar / 2 + 14, 16, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: pal.goldBorder),
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.3,
                colors: [
                  kBronze.withValues(alpha: pal.dark ? 0.20 : 0.16),
                  kBronze.withValues(alpha: pal.dark ? 0.04 : 0.03),
                  pal.surface,
                ],
                stops: const [0, 0.55, 1],
              ),
            ),
            child: Column(
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('roles.${user.role}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: pal.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    chip(
                      Text(
                        '${user.siteCode ?? '—'}  ·  ${user.employeeNo}',
                        style: TextStyle(color: pal.muted, fontSize: 12),
                      ),
                      pal.dark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.black.withValues(alpha: 0.04),
                    ),
                    const SizedBox(width: 8),
                    chip(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: green,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            tr('more.active'),
                            style: const TextStyle(
                              color: green,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      green.withValues(alpha: 0.10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // الدائرة: نصها طالع فوق البطاقة
          Positioned(
            top: -avatar / 2,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pal.bg, // حلقة بلون الخلفية تفصلها عن البطاقة
                boxShadow: [
                  BoxShadow(
                    color: kBronze.withValues(alpha: 0.22),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: AppAvatar(user.name, size: avatar),
            ),
          ),
        ],
      ),
    );
  }
}

/// نافذة اللغة الصغيرة من تحت
void _showLanguageSheet(BuildContext context) {
  final pal = Pal.of(context);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) {
      final p = Pal.of(ctx);
      final lang = AppLang.instance;

      // دائرة فيها رمز اللغة
      Widget badge(String text) => Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: kBronze.withValues(alpha: 0.12),
          border: Border.all(color: p.goldBorder),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: p.gold,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('more.language'),
                style: TextStyle(
                  color: p.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              sheetOption(
                context: ctx,
                selected: lang.isArabic,
                label: 'العربية',
                leading: badge('ع'),
                onSelect: () => lang.set('ar'),
              ),
              const SizedBox(height: 10),
              sheetOption(
                context: ctx,
                selected: !lang.isArabic,
                label: 'English',
                leading: badge('En'),
                onSelect: () => lang.set('en'),
              ),
            ],
          ),
        ),
      );
    },
  );
}