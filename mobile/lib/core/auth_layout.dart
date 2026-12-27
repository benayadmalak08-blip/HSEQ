import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import 'ui.dart';

/// نفس شكل شاشة الدخول بالضبط، لشاشات الحساب
/// (تغيير كلمة المرور أول مرة، استعادة كلمة المرور):
/// صورة الحقل خلفية أعلى الشاشة ← الشعار فوقها ← العنوان ← بطاقة زجاجية.
/// العنوان يظهر بالتدريج، والبطاقة تطلع من تحت، مثل الدخول.
class AuthLayout extends StatefulWidget {
  /// العنوان الكبير فوق البطاقة (مثل «مرحبًا بعودتك»)
  final String title;

  /// سطر ذهبي صغير تحت العنوان
  final String subtitle;

  /// أيقونة وعنوان البطاقة
  final IconData cardIcon;
  final String cardTitle;

  /// محتوى البطاقة (الخانات والزر)
  final Widget child;

  /// زر في أعلى البداية: رجوع أو خروج (اختياري)
  final Widget? leading;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.cardIcon,
    required this.cardTitle,
    required this.child,
    this.leading,
  });

  @override
  State<AuthLayout> createState() => _AuthLayoutState();
}

class _AuthLayoutState extends State<AuthLayout>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  late final Animation<double> _headFade = CurvedAnimation(
    parent: _enter,
    curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
  );
  late final Animation<Offset> _cardSlide = Tween(
    begin: const Offset(0, 0.6),
    end: Offset.zero,
  ).animate(CurvedAnimation(
    parent: _enter,
    curve: const Interval(0.3, 1.0, curve: Curves.easeOutCubic),
  ));
  late final Animation<double> _cardFade = CurvedAnimation(
    parent: _enter,
    curve: const Interval(0.3, 0.8, curve: Curves.easeOut),
  );

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = AppLang.instance;
    final imageH = MediaQuery.of(context).size.height * 0.48;

    return Scaffold(
      backgroundColor: kBg,
      body: Stack(
        children: [
          // ---------- صورة الحقل: نفس خلفية شاشة الدخول ----------
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: imageH,
            child: FadeTransition(
              opacity: _headFade,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/login_field.jpg',
                    fit: BoxFit.cover,
                    alignment: const Alignment(-0.55, 0),
                    filterQuality: FilterQuality.medium,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xCC000000),
                          Color(0x8C000000),
                          Color(0x4D000000),
                          kBg,
                        ],
                        stops: [0, 0.3, 0.65, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ---------- المحتوى ----------
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        FadeTransition(
                          opacity: _headFade,
                          child: Column(
                            children: [
                              // رجوع/خروج + اللغة
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 10, 12, 0),
                                child: Row(
                                  children: [
                                    if (widget.leading != null) widget.leading!,
                                    const Spacer(),
                                    TextButton.icon(
                                      onPressed: () => lang
                                          .set(lang.isArabic ? 'en' : 'ar'),
                                      icon:
                                          const Icon(Icons.language, size: 18),
                                      label: Text(lang.isArabic
                                          ? 'English'
                                          : 'العربية'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        backgroundColor: Colors.black
                                            .withValues(alpha: 0.35),
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 6),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Image.asset(
                                'assets/images/logo_full_dark.png',
                                width: 170,
                                filterQuality: FilterQuality.high,
                              ),
                            ],
                          ),
                        ),

                        const Spacer(),

                        // العنوان والسطر الذهبي فوق البطاقة مباشرة
                        FadeTransition(
                          opacity: _headFade,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              children: [
                                Text(
                                  widget.title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    shadows: [
                                      Shadow(
                                          color: Colors.black87,
                                          blurRadius: 16),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.subtitle,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: kBronze,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    shadows: [
                                      Shadow(
                                          color: Colors.black87,
                                          blurRadius: 12),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ---------- البطاقة الزجاجية (نفس الدخول) ----------
                        FadeTransition(
                          opacity: _cardFade,
                          child: SlideTransition(
                            position: _cardSlide,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28),
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(
                                        22, 26, 22, 24),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.07),
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.12),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(widget.cardIcon,
                                                color: kBronze, size: 28),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                widget.cardTitle,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 22),
                                        widget.child,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const Padding(
                          padding: EdgeInsets.only(bottom: 14, top: 14),
                          child: Text(
                            'HSEQ · MELLITAH · 2026',
                            style: TextStyle(
                              color: Color(0xFF75777F),
                              fontSize: 10.5,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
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