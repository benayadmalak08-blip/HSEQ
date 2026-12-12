import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/auth.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';

/// الرئيسية: التحية، بطاقة الحقل، أزرار البلاغ، آخر البلاغات.
class HomeTab extends StatelessWidget {
  /// فتح خانة من الشريط (مثلًا «جديد»)
  final ValueChanged<int> onOpen;

  const HomeTab({super.key, required this.onOpen});

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? tr('home.morning') : tr('home.evening');
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final user = Auth.instance.user!;
    final bottom = MediaQuery.of(context).padding.bottom;

    // إجراءات سريعة حسب الدور
    final actions = user.isSpecialist
        ? [
      (Icons.directions_walk_rounded, tr('type.UA')),
      (Icons.warning_amber_rounded, tr('type.UC')),
      (Icons.report_problem_outlined, tr('type.NM')),
      (Icons.personal_injury_outlined, tr('type.INC')),
    ]
        : [
      (Icons.fact_check_outlined, tr('home.to_review')),
      (Icons.description_outlined, tr('nav.reports')),
      (Icons.verified_outlined, tr('home.audits')),
      (Icons.notifications_outlined, tr('nav.notif')),
    ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(18, 8, 18, 110 + bottom),
        children: [
          // ---------- التحية ----------
          Row(
            children: [
              AppAvatar(user.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_greeting(),
                        style: TextStyle(color: pal.muted, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: pal.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const BellButton(),
            ],
          ),
          const SizedBox(height: 18),

          // ---------- بطاقة الحقل ----------
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: pal.dark
                    ? [const Color(0xFF221B10), const Color(0xFF121214)]
                    : [const Color(0xFFFFF6E6), Colors.white],
              ),
              border: Border.all(color: pal.goldBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        color: pal.gold, size: 18),
                    const SizedBox(width: 6),
                    Text(tr('home.my_site'),
                        style: TextStyle(color: pal.muted, fontSize: 13)),
                    const Spacer(),
                    Text(
                      tr('roles.${user.role}'),
                      style: TextStyle(
                        color: pal.gold,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  user.siteCode ?? '—',
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 14),
                // أرقام البلاغات تظهر بعد ربط البلاغات
                Row(
                  children: [
                    _Stat(label: tr('home.drafts'), value: '—'),
                    const SizedBox(width: 8),
                    _Stat(label: tr('home.sent'), value: '—'),
                    const SizedBox(width: 8),
                    _Stat(label: tr('home.returned'), value: '—'),
                  ],
                ),
              ],
            ),
          ),

          // ---------- الإجراءات السريعة ----------
          SectionTitle(user.isSpecialist ? tr('home.new_report') : tr('home.quick')),
          Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: actions[i].$1,
                    label: actions[i].$2,
                    onTap: () {
                      // الأخصائي: يفتح «جديد». المنسق: قيد الإنشاء
                      if (user.isSpecialist) {
                        onOpen(2);
                      } else {
                        showSoon(context);
                      }
                    },
                  ),
                ),
              ],
            ],
          ),

          // ---------- آخر البلاغات ----------
          SectionTitle(tr('home.recent')),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                Icon(Icons.inbox_outlined, color: pal.muted, size: 40),
                const SizedBox(height: 10),
                Text(
                  tr('home.no_reports'),
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user.isSpecialist
                      ? tr('home.no_reports_hint')
                      : tr('home.no_review_hint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// رقم صغير داخل بطاقة الحقل
class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: pal.dark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: pal.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: pal.text,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: pal.muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر إجراء سريع: أيقونة ذهبية فوق ونص تحت
class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Material(
      color: pal.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          height: 96,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: pal.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kBronze.withValues(alpha: pal.dark ? 0.12 : 0.14),
                ),
                child: Icon(icon, color: pal.gold, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: pal.text,
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}