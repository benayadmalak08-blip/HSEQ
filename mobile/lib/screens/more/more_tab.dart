import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/auth.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import 'settings_screen.dart';
import 'archive_screen.dart';
import '../actions/actions_screen.dart';



/// المزيد: رأس الحساب، بطاقة الحقل، «الإعدادات» (تفتح صفحتها)، الخروج.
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
    final bottom = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // الرأس فيه الجرس من الأصل
          PageHeader(tr('nav.more')),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 110 + bottom),
              children: [
                // ---------- الحساب ----------
                _ProfileHeader(user: user),
                const SizedBox(height: 14),

                // ---------- بطاقة الحقل ----------
                _SiteCard(user: user),
                const SizedBox(height: 18),
                // ---------- الأرشيف (UC-25) ----------
                SettingsGroup(
                  children: [
                    // ---------- الإجراءات (UC-49) ----------
                    SettingsRow(
                      icon: Icons.assignment_turned_in_outlined,
                      title: tr('act.title'),
                      trailing:
                      Icon(Icons.chevron_right, color: pal.muted, size: 22),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ActionsScreen()),
                      ),
                    ),
                    SettingsRow(
                      icon: Icons.inventory_2_outlined,
                      title: tr('arch.title'),
                      trailing:
                      Icon(Icons.chevron_right, color: pal.muted, size: 22),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ArchiveScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // ---------- الإعدادات: سطر واحد يفتح صفحتها ----------
                SettingsGroup(
                  children: [
                    SettingsRow(
                      icon: Icons.settings_outlined,
                      title: tr('more.settings'),
                      trailing:
                      Icon(Icons.chevron_right, color: pal.muted, size: 22),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                    ),
                  ],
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
                      height: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: kErrLine.withValues(alpha: 0.30)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.logout, color: kErr, size: 21),
                          const SizedBox(width: 10),
                          Text(
                            tr('more.logout'),
                            style: const TextStyle(
                              color: kErr,
                              fontSize: 15.5,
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

/// رأس الحساب: الدائرة في البداية، الشارات في الطرف الثاني،
/// وتحتهم الاسم والدور.
class _ProfileHeader extends StatelessWidget {
  final AppUser user;

  const _ProfileHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    const green = Color(0xFF34C17B);

    Widget pill(Widget child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: pal.border),
      ),
      child: child,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: pal.goldBorder, width: 1.5),
              ),
              child: AppAvatar(user.name, size: 72),
            ),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                pill(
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
                      const SizedBox(width: 6),
                      Text(
                        tr('more.active'),
                        style: const TextStyle(
                          color: green,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                pill(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.badge_outlined, color: pal.gold, size: 15),
                      const SizedBox(width: 6),
                      Text(
                        user.employeeNo,
                        style: TextStyle(
                          color: pal.text,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          user.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: pal.text,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          tr('roles.${user.role}'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: pal.muted, fontSize: 13),
        ),
      ],
    );
  }
}

/// بطاقة الحقل: تتبع المظهر (فاتحة في الفاتح، داكنة في الداكن)
class _SiteCard extends StatelessWidget {
  final AppUser user;

  const _SiteCard({required this.user});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: pal.dark
              ? const [Color(0xFF1F1C17), Color(0xFF141417)]
              : const [Color(0xFFFAF6EE), Colors.white],
        ),
        border: Border.all(color: pal.goldBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: kBronze.withValues(alpha: pal.dark ? 0.14 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.location_on_outlined, color: pal.gold, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.siteCode ?? '—',
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('home.my_site'),
                  style: TextStyle(color: pal.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}