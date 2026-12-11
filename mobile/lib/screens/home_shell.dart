import 'package:flutter/material.dart';

import '../core/auth.dart';
import '../l10n/strings.dart';
import 'change_password_screen.dart';

/// الهيكل الرئيسي بعد الدخول: الشريط السفلي والصفحات
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = Auth.instance.user!;
    final theme = Theme.of(context);

    // الخانة الوسطى: «جديد» للأخصائي، «الإشعارات» للمنسق
    final middle = user.isSpecialist
        ? NavigationDestination(
      icon: CircleAvatar(
        radius: 18,
        backgroundColor: theme.colorScheme.secondary,
        child: Icon(Icons.add, color: theme.colorScheme.onSecondary),
      ),
      label: tr('nav.new'),
    )
        : NavigationDestination(
      icon: const Icon(Icons.notifications_outlined),
      selectedIcon: const Icon(Icons.notifications),
      label: tr('nav.notif'),
    );

    final titles = [
      tr('nav.home'),
      tr('nav.list'),
      user.isSpecialist ? tr('nav.new') : tr('nav.notif'),
      tr('nav.reports'),
      tr('nav.more'),
    ];

    final pages = <Widget>[
      _Placeholder(title: titles[0], icon: Icons.home_outlined),
      _Placeholder(title: titles[1], icon: Icons.list_alt),
      _Placeholder(
        title: titles[2],
        icon: user.isSpecialist ? Icons.add_circle_outline : Icons.notifications_outlined,
      ),
      _Placeholder(title: titles[3], icon: Icons.description_outlined),
      const _MoreTab(),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(titles[_index])),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: tr('nav.home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.list_alt_outlined),
            selectedIcon: const Icon(Icons.list_alt),
            label: tr('nav.list'),
          ),
          middle,
          NavigationDestination(
            icon: const Icon(Icons.description_outlined),
            selectedIcon: const Icon(Icons.description),
            label: tr('nav.reports'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.more_horiz),
            label: tr('nav.more'),
          ),
        ],
      ),
    );
  }
}

/// صفحة مؤقتة لما لم يُبنَ بعد
class _Placeholder extends StatelessWidget {
  final String title;
  final IconData icon;

  const _Placeholder({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.outline;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: muted),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(tr('common.soon'), style: TextStyle(color: muted)),
        ],
      ),
    );
  }
}

/// المزيد: الحساب، اللغة، تغيير كلمة المرور، الخروج
class _MoreTab extends StatelessWidget {
  const _MoreTab();

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(tr('more.logout_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common.yes')),
          ),
        ],
      ),
    );
    if (ok == true) await Auth.instance.logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = Auth.instance.user!;
    final lang = AppLang.instance;
    final theme = Theme.of(context);

    return ListView(
      children: [
        // بطاقة الحساب
        ListTile(
          contentPadding: const EdgeInsets.all(16),
          leading: CircleAvatar(
            radius: 26,
            backgroundColor: theme.colorScheme.primary,
            child: Text(
              user.name.isNotEmpty ? user.name.characters.first : '?',
              style: TextStyle(
                color: theme.colorScheme.onPrimary,
                fontSize: 20,
              ),
            ),
          ),
          title: Text(user.name,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            '${tr('roles.${user.role}')}\n'
                '${user.employeeNo}${user.siteCode != null ? ' · ${user.siteCode}' : ''}',
          ),
          isThreeLine: true,
        ),
        const Divider(),

        // اللغة
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(tr('more.language')),
          trailing: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'ar', label: Text('العربية')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {lang.code},
            showSelectedIcon: false,
            onSelectionChanged: (s) => lang.set(s.first),
          ),
        ),

        // تغيير كلمة المرور
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: Text(tr('more.change_password')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
          ),
        ),
        const Divider(),

        // الخروج
        ListTile(
          leading: Icon(Icons.logout, color: theme.colorScheme.error),
          title: Text(tr('more.logout'),
              style: TextStyle(color: theme.colorScheme.error)),
          onTap: () => _confirmLogout(context),
        ),
      ],
    );
  }
}