import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/appearance.dart';
import '../../core/auth.dart';
import '../../core/my_cases.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../cases/filtered_cases_screen.dart';
import '../report/type_sheet.dart';
import 'cases_map.dart';

import '../../core/field_actions.dart';
import '../../core/review.dart';
import '../actions/actions_screen.dart';
import '../cases/case_detail_screen.dart';
import '../review/pending_list.dart';
import '../../core/quality.dart';
import '../quality/quality_screen.dart';

// ألوان ثابتة لكل نوع ولكل حالة (لا تتغيّر مع الترتيب)
const _blue = Color(0xFF4F7BFF);
const _green = Color(0xFF34C17B);
const _amber = Color(0xFFE0A030);
const _purple = Color(0xFF8B5CF6);
const _pink = Color(0xFFE0567A);

const _types = ['UA', 'UC', 'NM', 'INC'];

Color typeColor(String t) => switch (t) {
  'UA' => _blue,
  'UC' => _amber,
  'NM' => _purple,
  'INC' => _pink,
  _ => _blue,
};

Color stageColor(String s) => switch (s) {
  'InExecution' => _amber,
  'Closed' => _green,
  'Draft' => const Color(0xFF8A8E98),
  _ => _blue, // مراحل المراجعة والاعتماد
};

/// فتح صفحة بلاغات مفلترة (حالة أو نوع)
void _openList(BuildContext context, String title, Map<String, String> query) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => FilteredCasesScreen(title: title, query: query),
    ),
  );
}

// ============================================================
// حركات عامة
// ============================================================

/// تظهر البطاقة بتلاشٍ وانزلاق خفيف، كل بطاقة بعد التي قبلها
class _Reveal extends StatefulWidget {
  final int index;
  final Widget child;

  const _Reveal({required this.index, required this.child});

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _a =
  CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 70 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
            .animate(_a),
        child: widget.child,
      ),
    );
  }
}

/// رقم يعدّ من قيمته السابقة إلى الجديدة
class _CountUp extends StatelessWidget {
  final int? value; // null = لم يُحمّل بعد
  final TextStyle style;

  const _CountUp({required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    if (value == null) return Text('—', style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value!.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text('${v.round()}', style: style),
    );
  }
}

/// يصغر قليلًا عند الضغط
class _Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _Pressable({required this.child, required this.onTap});

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ============================================================
// الرئيسية
// ============================================================

/// الرئيسية: الرأس، العدّاد، الحالات، الرسم، الخريطة، الأنواع، آخر البلاغات
class HomeTab extends StatefulWidget {
  /// فتح خانة من الشريط (1 = البلاغات)
  final ValueChanged<int> onOpen;

  const HomeTab({super.key, required this.onOpen});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final store = MyCases.instance;
  final stats = MyStats.instance;

  @override
  void initState() {
    super.initState();
    if (Auth.instance.user!.isSpecialist) {
      if (!store.loaded) {
        store.refresh();
      } else {
        if (!stats.loaded) stats.load();
        if (!MyMap.instance.loaded) MyMap.instance.load();
      }
    } else {
      // المنسق: بانتظار مراجعتي + المُرجَع من الإدارة + الإجراءات المتأخرة
      ReviewInbox.instance.refresh();
      LateActions.instance.refresh();
      QualityStore.instance.refresh();
    }
  }

  /// «صباح الخير، سالم» من 5 الصبح لـ 12 الظهر، و«مساء الخير» باقي الوقت
  String _greeting(String fullName) {
    final h = DateTime.now().hour;
    final key = (h >= 5 && h < 12) ? 'home.morning' : 'home.evening';
    final first = fullName.trim().split(RegExp(r'\s+')).first;
    final comma = AppLang.instance.isArabic ? '،' : ',';
    return '${tr(key)}$comma $first';
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final user = Auth.instance.user!;
    final bottom = MediaQuery.of(context).padding.bottom;

    return ListenableBuilder(
      listenable: Listenable.merge([store, stats]),
      builder: (context, _) => RefreshIndicator(
        color: pal.gold,
        onRefresh: user.isSpecialist
            ? store.refresh
            : () => Future.wait([
                  ReviewInbox.instance.refresh(),
                  LateActions.instance.refresh(),
                  QualityStore.instance.refresh(),
                ]),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: 110 + bottom),
          children: [
            _Reveal(index: 0, child: _Header(greeting: _greeting(user.name))),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: user.isSpecialist
                    ? [
                  _Reveal(
                    index: 1,
                    child: _HeroCard(
                      stats: stats,
                      onTap: () => widget.onOpen(1),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Reveal(index: 2, child: _StatusRow(stats: stats)),
                  const SizedBox(height: 12),
                  _Reveal(index: 3, child: _ChartCard(stats: stats)),
                  const SizedBox(height: 12),
                  // خريطة البلاغات بألوان الخطورة
                  const _Reveal(index: 4, child: CasesMapCard()),
                  const SizedBox(height: 12),
                  _Reveal(index: 5, child: _TypeBarsCard(stats: stats)),
                  _Reveal(
                    index: 6,
                    child: _RecentCard(
                      store: store,
                      onViewAll: () => widget.onOpen(1),
                    ),
                  ),
                ]
                    : [_Reveal(index: 1, child: _CoordinatorQuick(onOpen: widget.onOpen))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// الرأس
// ============================================================

class _Header extends StatelessWidget {
  final String greeting;

  const _Header({required this.greeting});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final user = Auth.instance.user!;
    final top = MediaQuery.of(context).padding.top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/login_field.jpg',
              fit: BoxFit.cover,
              alignment: const Alignment(-0.55, 0),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xCC000000),
                    Color(0x8C000000),
                    Color(0xB3000000),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(18, top + 10, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Pill(
                      icon: Icons.location_on_outlined,
                      text: user.siteCode ?? '—',
                    ),
                    const Spacer(),
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: pal.dark
                            ? Colors.black.withValues(alpha: 0.35)
                            : Colors.white.withValues(alpha: 0.92),
                      ),
                      child: const BellButton(),
                    ),
                    const SizedBox(width: 10),
                    AppAvatar(user.name),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('roles.${user.role}'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13,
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

/// شارة شفافة فوق خلفية داكنة
class _Pill extends StatelessWidget {
  final IconData? icon;
  final String text;

  const _Pill({this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// البطاقة الكبيرة: عدّاد نسبة الإغلاق (يتعبّى بحركة)
// ============================================================

class _HeroCard extends StatelessWidget {
  final MyStats stats;
  final VoidCallback onTap;

  const _HeroCard({required this.stats, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return _Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF221D15), Color(0xFF111113)],
          ),
          border: Border.all(color: pal.goldBorder),
        ),
        child: Column(
          children: [
            Row(
              children: [
                _Pill(text: tr('home.my_reports')),
                const Spacer(),
                _CountUp(
                  value: stats.loaded ? stats.total : null,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  tr('home.reports_unit'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: stats.loaded ? stats.closureRate : 0),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => SizedBox(
                width: 170,
                height: 170,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(170, 170),
                      painter: _GaugePainter(
                        value: v,
                        track: Colors.white.withValues(alpha: 0.12),
                        color: kBronzeHi,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          stats.loaded ? '${(v * 100).round()}' : '—',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr('home.of_100'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    Positioned(
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tr('home.closure_rate'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr('home.closed_of')
                  .replaceAll('{c}', '${stats.closed}')
                  .replaceAll('{t}', '${stats.total}'),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// قوس 270° مفتوح من تحت
class _GaugePainter extends CustomPainter {
  final double value;
  final Color track;
  final Color color;

  const _GaugePainter({
    required this.value,
    required this.track,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 11.0;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    const start = math.pi * 3 / 4;
    const sweep = math.pi * 3 / 2;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, start, sweep, false, p..color = track);
    if (value > 0) {
      canvas.drawArc(
          rect, start, sweep * value.clamp(0.0, 1.0), false, p..color = color);
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.value != value || old.color != color || old.track != track;
}

// ============================================================
// المربعات الثلاثة (تنضغط)
// ============================================================

class _StatusRow extends StatelessWidget {
  final MyStats stats;

  const _StatusRow({required this.stats});

  @override
  Widget build(BuildContext context) {
    int? v(int n) => stats.loaded ? n : null;

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            color: _blue,
            value: v(stats.inReview),
            label: tr('home.in_review'),
            onTap: () => _openList(
                context, tr('home.in_review'), const {'status': 'review'}),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            color: _amber,
            value: v(stats.inExecution),
            label: tr('home.in_exec'),
            onTap: () => _openList(
                context, tr('home.in_exec'), const {'status': 'exec'}),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            color: _green,
            value: v(stats.closed),
            label: tr('home.closed'),
            onTap: () => _openList(
                context, tr('home.closed'), const {'status': 'closed'}),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final Color color;
  final int? value;
  final String label;
  final VoidCallback onTap;

  const _StatTile({
    required this.color,
    required this.value,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return _Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: pal.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: pal.muted, fontSize: 11.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _CountUp(
                    value: value,
                    style: TextStyle(
                      color: pal.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: pal.muted, size: 18),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// عنوان بطاقة بخط ذهبي جانبي
// ============================================================

class _CardTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const _CardTitle(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Row(
      children: [
        Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            color: pal.gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: pal.text,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

// ============================================================
// الرسم البياني: خطوط أو أعمدة، ولمس يُظهر القيمة
// ============================================================

class _ChartCard extends StatefulWidget {
  final MyStats stats;

  const _ChartCard({required this.stats});

  @override
  State<_ChartCard> createState() => _ChartCardState();
}

class _ChartCardState extends State<_ChartCard> {
  bool _bars = false;

  MyStats get stats => widget.stats;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final fmt = DateFormat('d/M');

    Widget body;
    String? footer;
    if (!stats.loaded && stats.error != null) {
      body = Center(
        child: TextButton(
          onPressed: stats.load,
          style: TextButton.styleFrom(foregroundColor: pal.gold),
          child: Text('${tr('list.load_failed')} · ${tr('common.retry')}'),
        ),
      );
    } else if (!stats.loaded || stats.series.isEmpty) {
      body = Center(child: CircularProgressIndicator(color: pal.gold));
    } else {
      body = AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _bars
            ? _BarsChart(key: const ValueKey('bars'), stats: stats)
            : _LineChart(key: const ValueKey('line'), stats: stats),
      );
      final peak = stats.series.reduce((a, b) => b.count > a.count ? b : a);
      footer = peak.count == 0
          ? tr('home.no_activity')
          : tr('home.peak')
          .replaceAll('{n}', '${peak.count}')
          .replaceAll('{d}', fmt.format(peak.date));
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitle(
            tr('home.stats'),
            trailing: _ModeToggle(
              bars: _bars,
              onChanged: (v) => setState(() => _bars = v),
            ),
          ),
          const SizedBox(height: 12),
          _RangePicker(stats: stats),
          const SizedBox(height: 16),
          SizedBox(height: 170, child: body),
          if (footer != null) ...[
            const SizedBox(height: 10),
            Text(footer, style: TextStyle(color: pal.muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

/// زرّان صغيران: خطوط / أعمدة
class _ModeToggle extends StatelessWidget {
  final bool bars;
  final ValueChanged<bool> onChanged;

  const _ModeToggle({required this.bars, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    Widget btn(IconData icon, bool selected, bool value) => GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 32,
        height: 28,
        decoration: BoxDecoration(
          color: selected ? pal.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: selected ? Border.all(color: pal.goldBorder) : null,
        ),
        child:
        Icon(icon, size: 17, color: selected ? pal.gold : pal.muted),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: pal.dark
            ? Colors.white.withValues(alpha: 0.04)
            : const Color(0xFFF1F2F4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.show_chart_rounded, !bars, false),
          btn(Icons.bar_chart_rounded, bars, true),
        ],
      ),
    );
  }
}

class _RangePicker extends StatelessWidget {
  final MyStats stats;

  const _RangePicker({required this.stats});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: pal.dark
            ? Colors.white.withValues(alpha: 0.04)
            : const Color(0xFFF1F2F4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final r in const [7, 30, 90])
            Expanded(
              child: GestureDetector(
                onTap: stats.range == r ? null : () => stats.load(r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: stats.range == r ? pal.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: stats.range == r
                        ? Border.all(color: pal.goldBorder)
                        : null,
                  ),
                  child: Text(
                    tr('home.r$r'),
                    style: TextStyle(
                      color: stats.range == r ? pal.gold : pal.muted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// إعدادات مشتركة بين الخطوط والأعمدة
class _Axis {
  final List<StatPoint> pts;
  final double maxY;
  final int every;

  _Axis(MyStats stats)
      : pts = stats.series,
        maxY = _maxY(stats.series),
        every = stats.series.length <= 7
            ? 1
            : (stats.bucket == 'week' ? 3 : 6);

  // أعلى المحور من مضاعفات 4 حتى تكون الأرقام صحيحة
  static double _maxY(List<StatPoint> pts) {
    var m = 0;
    for (final p in pts) {
      if (p.count > m) m = p.count;
    }
    final top = ((m * 1.2) / 4).ceil() * 4;
    return (top < 4 ? 4 : top).toDouble();
  }

  FlTitlesData titles(Pal pal) {
    final fmt = DateFormat('d/M');
    final style = TextStyle(color: pal.muted, fontSize: 10.5);
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 28,
          interval: maxY / 4,
          getTitlesWidget: (value, meta) =>
              Text(value.toInt().toString(), style: style),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 24,
          interval: 1,
          getTitlesWidget: (value, meta) {
            final i = value.round();
            if (value != i.toDouble() ||
                i < 0 ||
                i >= pts.length ||
                i % every != 0) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(fmt.format(pts[i].date), style: style),
            );
          },
        ),
      ),
    );
  }

  FlGridData grid(Pal pal) => FlGridData(
    show: true,
    drawVerticalLine: false,
    horizontalInterval: maxY / 4,
    getDrawingHorizontalLine: (_) =>
        FlLine(color: pal.border, strokeWidth: 1),
  );

  String tip(int i) => '${DateFormat('d/M').format(pts[i].date)}\n'
      '${pts[i].count} ${tr('home.reports_unit')}';
}

class _LineChart extends StatelessWidget {
  final MyStats stats;

  const _LineChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final ax = _Axis(stats);
    final pts = ax.pts;

    // الزمن من اليسار لليمين في اللغتين
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (pts.length - 1).toDouble(),
          minY: 0,
          maxY: ax.maxY,
          borderData: FlBorderData(show: false),
          gridData: ax.grid(pal),
          titlesData: ax.titles(pal),
          lineTouchData: LineTouchData(
            // خط متقطع عمودي + نقطة عند اللمس
            getTouchedSpotIndicator: (bar, indexes) => indexes
                .map((_) => TouchedSpotIndicatorData(
              FlLine(
                color: pal.gold.withValues(alpha: 0.7),
                strokeWidth: 1,
                dashArray: [4, 3],
              ),
              FlDotData(
                show: true,
                getDotPainter: (_, __, ___, ____) =>
                    FlDotCirclePainter(
                      radius: 4.5,
                      color: pal.gold,
                      strokeWidth: 2,
                      strokeColor: pal.surface,
                    ),
              ),
            ))
                .toList(),
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) =>
              pal.dark ? const Color(0xFF26272C) : Colors.white,
              getTooltipItems: (spots) => spots
                  .map((s) => LineTooltipItem(
                ax.tip(s.x.toInt()),
                TextStyle(
                  color: pal.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ))
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < pts.length; i++)
                  FlSpot(i.toDouble(), pts[i].count.toDouble()),
              ],
              isCurved: true,
              curveSmoothness: 0.25,
              preventCurveOverShooting: true,
              color: pal.gold,
              barWidth: 2,
              isStrokeCapRound: true,
              dotData: FlDotData(show: pts.length <= 7),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    pal.gold.withValues(alpha: 0.25),
                    pal.gold.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarsChart extends StatelessWidget {
  final MyStats stats;

  const _BarsChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final ax = _Axis(stats);
    final pts = ax.pts;
    final width = pts.length <= 7 ? 16.0 : (pts.length <= 13 ? 12.0 : 5.0);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: ax.maxY,
          alignment: BarChartAlignment.spaceBetween,
          borderData: FlBorderData(show: false),
          gridData: ax.grid(pal),
          titlesData: ax.titles(pal),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) =>
              pal.dark ? const Color(0xFF26272C) : Colors.white,
              getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                ax.tip(group.x),
                TextStyle(
                  color: pal.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < pts.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: pts[i].count.toDouble(),
                    width: width,
                    color: pts[i].count == 0 ? pal.border : pal.gold,
                    borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// مقارنة الأنواع بأشرطة تكبر بحركة (تنضغط)
// ============================================================

class _TypeBarsCard extends StatelessWidget {
  final MyStats stats;

  const _TypeBarsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    var maxN = 0;
    for (final t in _types) {
      maxN = math.max(maxN, stats.byType[t] ?? 0);
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitle(tr('home.by_type')),
          const SizedBox(height: 10),
          for (final t in _types)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _openList(context, tr('type.$t'), {'type': t}),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        tr('type.$t'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: pal.text, fontSize: 12.5),
                      ),
                    ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: maxN == 0 ? 0 : (stats.byType[t] ?? 0) / maxN,
                        ),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: v,
                            minHeight: 8,
                            backgroundColor: pal.border,
                            color: typeColor(t),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 26,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _CountUp(
                          value: stats.loaded ? (stats.byType[t] ?? 0) : null,
                          style: TextStyle(
                            color: pal.text,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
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

// ============================================================
// آخر البلاغات
// ============================================================

class _RecentCard extends StatelessWidget {
  final MyCases store;
  final VoidCallback onViewAll;

  const _RecentCard({required this.store, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final items = store.items.take(3).toList();

    Widget body;
    if (items.isNotEmpty) {
      body = AppCard(
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 20, color: pal.border),
              _RecentRow(item: items[i], onTap: onViewAll),
            ],
          ],
        ),
      );
    } else if (!store.loaded && store.loading) {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(color: pal.gold)),
      );
    } else {
      body = _Empty(hint: tr('home.no_reports_hint'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: SectionTitle(tr('home.recent'))),
            if (items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextButton(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(foregroundColor: pal.gold),
                  child: Text(tr('home.view_all')),
                ),
              ),
          ],
        ),
        body,
      ],
    );
  }
}

class _RecentRow extends StatelessWidget {
  final CaseSummary item;
  final VoidCallback onTap;

  const _RecentRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final sc = stageColor(item.stage);

    final fallback = Container(
      color: typeColor(item.type).withValues(alpha: 0.14),
      child: Icon(caseTypeIcon(item.type),
          color: typeColor(item.type), size: 24),
    );

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 56,
              height: 56,
              child: item.firstPhoto == null
                  ? fallback
                  : Image.network(
                storageUrl(item.firstPhoto!),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.referenceNo,
                        style: TextStyle(
                          color: pal.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    if (item.eventDate != null)
                      Text(
                        item.eventDate!.split('T').first,
                        style: TextStyle(color: pal.muted, fontSize: 11),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: pal.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: sc.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tr('stage.${item.stage}'),
                    style: TextStyle(
                      color: sc,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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

class _Empty extends StatelessWidget {
  final String hint;

  const _Empty({required this.hint});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return AppCard(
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
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(color: pal.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// المنسق: وصول سريع + ما ينتظر مراجعته + المُرجَع من الإدارة + الإجراءات المتأخرة
// (الـ SRS: «الرئيسية: ما ينتظر مراجعته، والمُرجَع من الإدارة، والإجراءات المتأخرة»)
// ============================================================

class _CoordinatorQuick extends StatelessWidget {
  final ValueChanged<int> onOpen;

  const _CoordinatorQuick({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final inbox = ReviewInbox.instance;
    final late = LateActions.instance;
    final pal = Pal.of(context);

    void openPending() => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PendingScreen()),
        );

    return ListenableBuilder(
      listenable: Listenable.merge([inbox, late, QualityStore.instance]),
      builder: (context, _) {
        final site = inbox.fromSite;
        final hq = inbox.fromHq;
        final n = inbox.items.length;

        final List<(IconData, String, VoidCallback)> actions = [
          (
            Icons.fact_check_outlined,
            n > 0 ? '${tr('home.to_review')} ($n)' : tr('home.to_review'),
            openPending,
          ),
          (Icons.description_outlined, tr('nav.reports'), () => onOpen(3)),
          // وحدة الجودة (UC-32): الرقم = المُرجَع + بانتظار إقفال الإجراء
          (
            Icons.verified_outlined,
            QualityStore.instance.counts.needsMe > 0
                ? '${tr('home.audits')} (${QualityStore.instance.counts.needsMe})'
                : tr('home.audits'),
            () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const QualityScreen()),
              );
              QualityStore.instance.refresh();
            },
          ),
          // بلاغات الحقل (الإشعارات من الجرس فوق، حتى لا تتكرر)
          (Icons.list_alt_rounded, tr('site.cases_title'), () => onOpen(1)),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(tr('home.quick')),
            Row(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: actions[i].$1,
                      label: actions[i].$2,
                      onTap: actions[i].$3,
                    ),
                  ),
                ],
              ],
            ),

            // ---------- 1) ما ينتظر مراجعته ----------
            SectionTitle(tr('rev.pending')),
            if (inbox.loading && !inbox.loaded)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (inbox.error != null && inbox.items.isEmpty)
              PendingEmpty(text: tr('rev.load_failed'))
            else if (site.isEmpty)
              _Empty(hint: tr('home.no_review_hint'))
            else ...[
              for (final item in site.take(5)) ...[
                PendingTile(item: item),
                const SizedBox(height: 10),
              ],
              if (site.length > 5)
                TextButton(
                  onPressed: openPending,
                  style: TextButton.styleFrom(foregroundColor: pal.gold),
                  child: Text('${tr('rev.view_all')} (${site.length})'),
                ),
            ],

            // ---------- 2) المُرجَع من الإدارة ----------
            if (hq.isNotEmpty) ...[
              SectionTitle('${tr('home.from_hq')} (${hq.length})'),
              for (final item in hq) ...[
                PendingTile(item: item),
                const SizedBox(height: 10),
              ],
            ],

            // ---------- 3) الإجراءات المتأخرة ----------
            Row(
              children: [
                Expanded(
                  child: SectionTitle(
                    late.items.isEmpty
                        ? tr('home.late_actions')
                        : '${tr('home.late_actions')} (${late.items.length})',
                  ),
                ),
                if (late.items.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const ActionsScreen(initialFilter: 'late'),
                        ),
                      ),
                      style: TextButton.styleFrom(foregroundColor: pal.gold),
                      child: Text(tr('home.view_all')),
                    ),
                  ),
              ],
            ),
            if (late.loading && !late.loaded)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (late.items.isEmpty)
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        color: Color(0xFF34C17B), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        late.error != null
                            ? tr('act.load_failed')
                            : tr('home.no_late_actions'),
                        style: TextStyle(color: pal.muted, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final a in late.items.take(3)) ...[
                _LateActionTile(action: a),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

/// إجراء متأخر: البلاغ، والوصف، والجهة المسؤولة، والموعد بالأحمر. يفتح البلاغ
class _LateActionTile extends StatelessWidget {
  final FieldAction action;

  const _LateActionTile({required this.action});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final a = action;

    return _Pressable(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              CaseDetailScreen(id: a.caseId, referenceNo: a.referenceNo),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kErrLine.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kErrLine.withValues(alpha: 0.12),
              ),
              child: const Icon(Icons.schedule_rounded,
                  color: kErrLine, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.referenceNo,
                      style: TextStyle(
                          color: pal.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(a.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pal.text, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  Text('${a.department} · ${tr('act.due')}: ${a.dueDate}',
                      style: const TextStyle(color: kErrLine, fontSize: 11.5)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: pal.muted, size: 20),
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
    return _Pressable(
      onTap: onTap,
      child: Container(
        height: 96,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: pal.surface,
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
                color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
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
    );
  }
}