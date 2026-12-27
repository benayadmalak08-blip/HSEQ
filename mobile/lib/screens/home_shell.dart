import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/appearance.dart';
import '../core/auth.dart';
import '../core/ui.dart';
import '../l10n/strings.dart';
import '../widgets/app_widgets.dart';
import 'home/home_tab.dart';
import 'more/more_tab.dart';
import 'report/type_sheet.dart';
import 'reports/reports_tab.dart';
import 'cases/my_cases_tab.dart';
import 'review/site_cases_tab.dart';
import 'review/site_reports_tab.dart';


/// الهيكل بعد الدخول: الصفحات + شريط سفلي زجاجي.
/// الأخصائي: زر «+» في النص يفتح أنواع البلاغ. المنسق: بدون زر وسط،
/// والإشعارات من الجرس فوق فقط (حتى لا تتكرر).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final user = Auth.instance.user!;

    // الترتيب ثابت: 0 الرئيسية، 1 البلاغات، 2 (غير مستخدم: «+» يفتح نافذة)، 3 التقارير، 4 المزيد
    final pages = <Widget>[
      HomeTab(onOpen: (i) => setState(() => _index = i)),
      // البلاغات: الأخصائي يشوف بلاغاته. المنسق: كل بلاغات الحقل (FR-26)
      user.isSpecialist ? const MyCasesTab() : const SiteCasesTab(),
      // 2: غير مستخدم («+» يفتح نافذة أنواع البلاغ)
      SoonPage(title: tr('nav.new'), icon: Icons.add_circle_outline),
      // التقارير: الأخصائي يعبّئ تقاريره. المنسق: تقارير الحقل وحالاتها
      user.isSpecialist ? const ReportsTab() : const SiteReportsTab(),
      // بدون const عمدًا: حتى تتحدّث النصوص فورًا لما تتبدّل اللغة
      // ignore: prefer_const_constructors
      MoreTab(),
    ];

    return Scaffold(
      backgroundColor: pal.bg,
      extendBody: true, // المحتوى يمر تحت الشريط الزجاجي
      // انتقال ناعم بين الصفحات (ظهور تدريجي مع تحريك خفيف)
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.02),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(_index), child: pages[_index]),
      ),
      bottomNavigationBar: _GlassNav(
        index: _index,
        specialist: user.isSpecialist,
        onTap: (i) => setState(() => _index = i),
        onNew: () => startNewCase(context),
      ),
    );
  }
}

// ============================================================
// الشريط السفلي: كبسولة زجاجية صغيرة في النص، أيقونات بس.
// المختار (أو اللي تحته الماوس) تطلع أيقونته لفوق ويظهر اسمه تحتها.
// ============================================================

class _GlassNav extends StatefulWidget {
  final int index;
  final bool specialist;
  final ValueChanged<int> onTap;
  final VoidCallback onNew;

  const _GlassNav({
    required this.index,
    required this.specialist,
    required this.onTap,
    required this.onNew,
  });

  @override
  State<_GlassNav> createState() => _GlassNavState();
}

class _GlassNavState extends State<_GlassNav> {
  static const _barH = 56.0;
  static const _move = Duration(milliseconds: 450);
  static const _curve = Cubic(0.4, 0, 0.2, 1); // نفس منحنى المثال

  int? _hover; // الخانة اللي تحت الماوس

  void _tap(int i) {
    if (i == widget.index) return;
    HapticFeedback.selectionClick();
    widget.onTap(i);
  }

  Widget _item(Pal pal, int i, IconData icon, IconData active, String label) {
    final on = widget.index == i;
    final lifted = on || _hover == i;
    final color = on ? pal.gold : (lifted ? pal.text : pal.muted);

    return Expanded(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = i),
        onExit: (_) => setState(() => _hover = null),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tap(i),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // يملأ الخانة كاملة حتى يكون الاسم تحت الأيقونة مش فوقها
              const SizedBox.expand(),
              // الأيقونة: تطلع لفوق شوية
              AnimatedSlide(
                duration: _move,
                curve: _curve,
                offset: Offset(0, lifted ? -0.28 : 0),
                child: Icon(on ? active : icon, color: color, size: 21),
              ),
              // الاسم: يظهر تحت الأيقونة
              Positioned(
                bottom: 7,
                child: AnimatedOpacity(
                  duration: _move,
                  curve: _curve,
                  opacity: lifted ? 1 : 0,
                  child: AnimatedSlide(
                    duration: _move,
                    curve: _curve,
                    offset: Offset(0, lifted ? 0 : 0.6),
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        color: color,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // زر «+» للأخصائي: دائرة ذهبية طالعة فوق الشريط، يفتح أنواع البلاغ
  Widget _newButton(Pal pal) => Expanded(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onNew();
      },
      child: Transform.translate(
        offset: const Offset(0, -20),
        child: Center(
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // حلقة بلون الخلفية تفصله عن الشريط
              border: Border.all(color: pal.bg, width: 3),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [kBronzeHi, kBronze],
              ),
              boxShadow: [
                BoxShadow(
                  color: kBronze.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.add_rounded,
                color: kBronzeInk, size: 24),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: 14 + bottom),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          // صغير في النص مثل المثال (أصغر شوية للمنسق لأن خاناته 4)
          constraints:
          BoxConstraints(maxWidth: widget.specialist ? 300 : 260),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              height: _barH,
              child: Stack(
                clipBehavior: Clip.none, // حتى الزر «+» يطلع فوق الشريط
                children: [
                  // خلفية الشريط: زجاج ضبابي + ظل ناعم
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(_barH / 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: pal.dark ? 0.45 : 0.10),
                            blurRadius: 26,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(_barH / 2),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: Container(
                            decoration: BoxDecoration(
                              color: pal.dark
                                  ? const Color(0xFF1A1B1F)
                                  .withValues(alpha: 0.80)
                                  : Colors.white.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(_barH / 2),
                              border: Border.all(
                                color: pal.dark
                                    ? Colors.white.withValues(alpha: 0.07)
                                    : Colors.black.withValues(alpha: 0.05),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // العناصر
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        _item(pal, 0, Icons.home_outlined, Icons.home_rounded,
                            tr('nav.home')),
                        _item(pal, 1, Icons.list_alt_outlined,
                            Icons.list_alt_rounded, tr('nav.list')),
                        // «+» للأخصائي فقط؛ المنسق إشعاراته من الجرس فوق
                        if (widget.specialist) _newButton(pal),
                        _item(pal, 3, Icons.description_outlined,
                            Icons.description_rounded, tr('nav.reports')),
                        _item(pal, 4, Icons.more_horiz_rounded,
                            Icons.more_horiz_rounded, tr('nav.more')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SoonPage extends StatelessWidget {
  final String title;
  final IconData icon;

  const SoonPage({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(title),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: kBronze.withValues(alpha: 0.08),
                      border: Border.all(color: pal.goldBorder),
                    ),
                    child: Icon(icon, color: pal.gold, size: 34),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr('common.soon'),
                    style: TextStyle(color: pal.muted, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}