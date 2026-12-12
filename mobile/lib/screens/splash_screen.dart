import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../core/logo_paths.dart';

/// شاشة البداية (حوالي 5 ثواني):
/// نقطة تمتد خطًا ← رسم حواف الشعار بخط رفيع ونقاط ← رسم القوس الذهبي ←
/// تعبئة الشعار من الأسفل ← ظهور HSEQ ثم العبارة ←
/// اختفاء الكتابة، رجوع الرمز للوسط وتكبيره حتى يملأ الشاشة ← شاشة الدخول.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

const int _totalMs = 5300;
const String _struct = 'assets/images/logo_struct.png';
const String _swoosh = 'assets/images/logo_swoosh.png';

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalMs),
    );
    // ننتقل لشاشة الدخول والتكبير مازال شغالًا (عند 4.9 ثانية)،
    // فيتداخل الاثنان بدل ما تقف الشاشة داكنة لحظة.
    _c.addListener(_handOff);
    _c.forward();
  }

  bool _handedOff = false;

  void _handOff() {
    if (!_handedOff && _c.value * _totalMs >= 4900) {
      _handedOff = true;
      widget.onFinished();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_handOff);
    _c.dispose();
    super.dispose();
  }

  /// تقدّم مرحلة (0 → 1) بين وقتين بالمللي ثانية
  double _seg(int fromMs, int toMs, Curve curve) {
    final ms = _c.value * _totalMs;
    final v = ((ms - fromMs) / (toMs - fromMs)).clamp(0.0, 1.0);
    return curve.transform(v);
  }

  /// جزء من صورة الشعار، محدد بإحداثيات الصورة الأصلية (891×657)
  Widget _part(String asset, Rect rect) => ClipRect(
    clipper: _LogoClip(rect),
    child: Image.asset(asset, fit: BoxFit.fill),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.ink,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          // الدخول
          final intro = _seg(0, 900, Curves.easeOut);
          final markDraw = _seg(600, 2300, Curves.easeInOut);
          final swooshDraw = _seg(1400, 2600, Curves.easeInOut);
          final fill = _seg(2400, 3200, Curves.easeInOutCubic);
          final outlineFade = _seg(2800, 3400, Curves.easeOut);
          final move = _seg(3000, 3800, Curves.easeInOutCubic);
          final text = _seg(3100, 3800, Curves.easeOutCubic);
          final tag = _seg(3500, 4100, Curves.easeOutCubic);

          // الخروج: الكتابة تختفي، الرمز يرجع للوسط ويكبر حتى يملأ الشاشة
          final textOut = _seg(4300, 4600, Curves.easeOut);
          final recenter = _seg(4300, 4700, Curves.easeInOutCubic);
          final zoom = _seg(4500, _totalMs, Curves.easeInCubic);
          final fadeOut = _seg(4900, _totalMs, Curves.easeIn);

          // الرمز يبدأ كبيرًا في الوسط، ثم يصغر وينزاح لليسار ليفسح لـ HSEQ
          final width = 320 * (1.4 - 0.4 * move);
          final shift = 238.5 * (width / 891) * math.max(1 - move, recenter);

          return Stack(
            fit: StackFit.expand,
            children: [
              // خلفية داكنة بإضاءة خفيفة في الوسط
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.1),
                    radius: 0.9,
                    colors: [Color(0xFF24262B), Brand.ink],
                  ),
                ),
              ),

              Center(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Transform.translate(
                    offset: Offset(shift, 0),
                    // OverflowBox: يسمح للشعار الكبير أن يتجاوز عرض الهاتف
                    child: OverflowBox(
                      minWidth: width,
                      maxWidth: width,
                      maxHeight: double.infinity,
                      child: Opacity(
                        opacity: 1 - fadeOut,
                        // التكبير حول مركز الرمز (x = 207، y = 281 من 891×657)
                        child: Transform.scale(
                          scale: 1 + 12 * zoom,
                          alignment: const Alignment(-0.535, -0.145),
                          child: AspectRatio(
                            aspectRatio: 891 / 657,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // تعبئة الرمز الفضي من الأسفل للأعلى
                                _part(
                                  _struct,
                                  Rect.fromLTRB(0, 405 - 250 * fill, 385, 420),
                                ),
                                // تعبئة القوس من اليسار لليمين
                                _part(
                                  _swoosh,
                                  Rect.fromLTRB(0, 0, 30 + 350 * fill, 420),
                                ),
                                // كلمة HSEQ ووصفها
                                Opacity(
                                  opacity: text * (1 - textOut),
                                  child: Transform.translate(
                                    offset: Offset(24 * (1 - text), 0),
                                    child: _part(
                                      _struct,
                                      const Rect.fromLTRB(385, 0, 891, 420),
                                    ),
                                  ),
                                ),
                                // Safer Today .. Stronger Tomorrow
                                Opacity(
                                  opacity: tag * (1 - textOut),
                                  child: Transform.translate(
                                    offset: Offset(0, 10 * (1 - tag)),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        _part(
                                          _struct,
                                          const Rect.fromLTRB(0, 420, 891, 657),
                                        ),
                                        _part(
                                          _swoosh,
                                          const Rect.fromLTRB(0, 420, 891, 657),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                // الحواف المرسومة والنقاط
                                CustomPaint(
                                  painter: _OutlinePainter(
                                    intro: intro,
                                    mark: markDraw,
                                    swoosh: swooshDraw,
                                    fade: outlineFade,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// قصّ بإحداثيات الصورة الأصلية
class _LogoClip extends CustomClipper<Rect> {
  final Rect r;

  const _LogoClip(this.r);

  @override
  Rect getClip(Size size) {
    final k = size.width / 891;
    return Rect.fromLTRB(r.left * k, r.top * k, r.right * k, r.bottom * k);
  }

  @override
  bool shouldReclip(_LogoClip old) => old.r != r;
}

/// يرسم الحواف تدريجيًا بخط رفيع بدون لمعان، مع نقاط مفرغة عند الزوايا
class _OutlinePainter extends CustomPainter {
  final double intro;
  final double mark;
  final double swoosh;
  final double fade;

  const _OutlinePainter({
    required this.intro,
    required this.mark,
    required this.swoosh,
    required this.fade,
  });

  static Path _toPath(List<double> p, double k) {
    final path = Path()..moveTo(p[0] * k, p[1] * k);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i] * k, p[i + 1] * k);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 891;
    _drawIntro(canvas, k);
    final a = 1 - fade;
    if (a <= 0) return;
    _drawSet(canvas, kMarkPaths, mark, Brand.silver, a, k, 1);
    _drawSet(canvas, kSwooshPaths, swoosh, Brand.gold, a, k, 5);
  }

  // نقطة صغيرة في وسط الرمز تمتد خطًا رفيعًا ثم تختفي
  void _drawIntro(Canvas c, double k) {
    if (intro <= 0 || intro >= 1) return;
    final center = Offset(207 * k, 281 * k);
    final grow = (intro / 0.35).clamp(0.0, 1.0);
    final stretch = ((intro - 0.35) / 0.65).clamp(0.0, 1.0);
    final opacity = 1 - stretch * stretch;
    final half = 90 * k * stretch;

    c.drawLine(
      center - Offset(half, 0),
      center + Offset(half, 0),
      Paint()
        ..color = Brand.silver.withValues(alpha: opacity)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.8 * grow,
    );
  }

  void _drawSet(
      Canvas c,
      List<List<double>> sets,
      double t,
      Color color,
      double a,
      double k,
      int nodeEvery,
      ) {
    if (t <= 0) return;
    const stagger = 0.35;
    final n = sets.length;

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: 0.9 * a);
    // نقاط الزوايا: دوائر صغيرة مفرغة مثل أداة القلم في برامج التصميم
    final nodeFill = Paint()..color = Brand.ink.withValues(alpha: a);
    final nodeRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.9 * a);
    final tip = Paint()..color = Colors.white.withValues(alpha: a);

    for (var i = 0; i < n; i++) {
      final start = n == 1 ? 0.0 : stagger * i / (n - 1);
      final local = ((t - start) / (1 - stagger)).clamp(0.0, 1.0);
      if (local <= 0) continue;

      final pts = sets[i];
      final metric = _toPath(pts, k).computeMetrics().first;
      final len = metric.length * local;
      c.drawPath(metric.extractPath(0, len), line);

      // نقاط الزوايا التي وصلها الرسم
      var acc = 0.0;
      for (var j = 0; j < pts.length ~/ 2; j++) {
        if (j > 0) {
          final dx = (pts[2 * j] - pts[2 * j - 2]) * k;
          final dy = (pts[2 * j + 1] - pts[2 * j - 1]) * k;
          acc += math.sqrt(dx * dx + dy * dy);
        }
        if (acc > len) break;
        if (j % nodeEvery == 0) {
          final o = Offset(pts[2 * j] * k, pts[2 * j + 1] * k);
          c.drawCircle(o, 2.2, nodeFill);
          c.drawCircle(o, 2.2, nodeRing);
        }
      }

      // رأس القلم: نقطة بيضاء صغيرة بدون لمعان
      if (local < 1) {
        final pos = metric.getTangentForOffset(len)?.position;
        if (pos != null) c.drawCircle(pos, 1.5, tip);
      }
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter old) =>
      old.intro != intro ||
          old.mark != mark ||
          old.swoosh != swoosh ||
          old.fade != fade;
}