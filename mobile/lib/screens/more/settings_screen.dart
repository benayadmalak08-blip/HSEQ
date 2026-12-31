import 'package:flutter/material.dart';
import '../../core/auth.dart';
import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../change_password_screen.dart';
import '../change_email_screen.dart';
import 'appearance_sheet.dart';

/// الإعدادات: التفضيلات (اللغة، المظهر) والأمان (كلمة المرور، البريد).
/// أي إعداد جديد يُضاف هنا حتى تبقى صفحة «المزيد» قصيرة.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    // يُعاد البناء عند تغيّر اللغة أو المظهر أو البريد حتى تتحدّث القيم فورًا
    return ListenableBuilder(
      listenable: Listenable.merge(
          [AppLang.instance, AppAppearance.instance, Auth.instance]),
      builder: (context, _) {
        final lang = AppLang.instance;

        Widget chevron() =>
            Icon(Icons.chevron_right, color: pal.muted, size: 22);

        Widget valueAndChevron(String value) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: TextStyle(color: pal.muted, fontSize: 13)),
            const SizedBox(width: 4),
            chevron(),
          ],
        );

        return Scaffold(
          backgroundColor: pal.bg,
          body: SafeArea(
            child: Column(
              children: [
                // الرأس: رجوع + العنوان في النص
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.arrow_back_rounded,
                            color: pal.text, size: 24),
                      ),
                      Expanded(
                        child: Text(
                          tr('more.settings'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: pal.text,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    children: [
                      // ---------- بياناتي (UC-44، FR-11): للقراءة فقط ----------
                      if (Auth.instance.user != null) ...[
                        _MyData(user: Auth.instance.user!),
                        const SizedBox(height: 14),
                      ],
                      // ---------- التفضيلات ----------
                      SettingsGroup(
                        children: [
                          SettingsRow(
                            icon: Icons.language,
                            title: tr('more.language'),
                            trailing: valueAndChevron(
                                lang.isArabic ? 'العربية' : 'English'),
                            onTap: () => showLanguageSheet(context),
                          ),
                          SettingsRow(
                            icon: Icons.contrast_rounded,
                            title: tr('more.appearance'),
                            trailing: valueAndChevron(
                                modeLabel(AppAppearance.instance.mode)),
                            onTap: () => showAppearanceSheet(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // ---------- الأمان ----------
                      SettingsGroup(
                        children: [
                          SettingsRow(
                            icon: Icons.key_outlined,
                            title: tr('more.change_password'),
                            trailing: chevron(),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ChangePasswordScreen(),
                              ),
                            ),
                          ),
                          // الموظف يغيّر بريده بنفسه برمز يوصل للبريد الجديد
                          SettingsRow(
                            icon: Icons.alternate_email_rounded,
                            title: tr('more.change_email'),
                            trailing: chevron(),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ChangeEmailScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// مجموعة: بطاقة واحدة فيها عدة أسطر بينها فاصل رفيع
class SettingsGroup extends StatelessWidget {
  final List<Widget> children;

  const SettingsGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 52,
                endIndent: 16,
                color: pal.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// سطر إعداد: أيقونة داخل مربع صغير + عنوان + عنصر في النهاية
class SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  const SettingsRow({
    super.key,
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: pal.gold, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: pal.text,
                  fontSize: 15,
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

/// نافذة اللغة الصغيرة من تحت
void showLanguageSheet(BuildContext context) {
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
          color: kBronze.withValues(alpha: 0.10),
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

/// بطاقة «بياناتي»: الاسم، والرقم الوظيفي، والدور، والمكان، والبريد (FR-11)
class _MyData extends StatelessWidget {
  final AppUser user;

  const _MyData({required this.user});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    Widget value(String v) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: Text(
        v,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: TextStyle(
          color: pal.text,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    final place = user.siteCode == null || user.siteCode!.isEmpty
        ? tr('me.hq')
        : '${tr('weekly.site')} ${user.siteCode}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
          child: Text(
            tr('me.title'),
            style: TextStyle(
              color: pal.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.person_outline_rounded,
              title: tr('me.name'),
              trailing: value(user.name),
            ),
            SettingsRow(
              icon: Icons.badge_outlined,
              title: tr('login.empno'),
              trailing: value(user.employeeNo),
            ),
            SettingsRow(
              icon: Icons.work_outline_rounded,
              title: tr('me.role'),
              trailing: value(tr('roles.${user.role}')),
            ),
            SettingsRow(
              icon: Icons.place_outlined,
              title: tr('me.place'),
              trailing: value(place),
            ),
            SettingsRow(
              icon: Icons.alternate_email_rounded,
              title: tr('me.email'),
              trailing: value(user.email ?? '—'),
            ),
          ],
        ),
        // الاسم والرقم والدور للاطلاع فقط، والبريد يتغيّر من «تغيير البريد»
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, top: 8),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: pal.muted, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tr('me.note'),
                  style: TextStyle(color: pal.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}