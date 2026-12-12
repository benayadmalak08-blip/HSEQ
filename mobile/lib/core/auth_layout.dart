import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import 'ui.dart';

/// نفس قالب شاشة الدخول، لشاشات الحساب (تغيير كلمة المرور، استعادة كلمة المرور...):
/// اللغة فوق ← الشعار ← صورة المصفاة والعنوان فوق انعكاس الماء ← بطاقة زجاجية.
/// البطاقة تطلع من تحت، والعنوان يظهر بالتدريج، مثل الدخول.
class AuthLayout extends StatefulWidget {
  /// العنوان الكبير فوق الصورة (مثل «مرحبًا بعودتك»)
  final String title;

  /// السطر الذهبي تحته بين خطين رفيعين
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

  Widget _thinLine() => Expanded(
    child: Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: kBronze.withValues(alpha: 0.35),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lang = AppLang.instance;

    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                  FadeTransition(
                    opacity: _headFade,
                    child: Column(
                      children: [
                        // رجوع/خروج + اللغة
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 12, 0),
                          child: Row(
                            children: [
                              if (widget.leading != null) widget.leading!,
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () =>
                                    lang.set(lang.isArabic ? 'en' : 'ar'),
                                icon: const Icon(Icons.language, size: 18),
                                label: Text(
                                    lang.isArabic ? 'English' : 'العربية'),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFCDD1D9),
                                  backgroundColor:
                                  Colors.white.withValues(alpha: 0.06),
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
                          width: 250,
                          filterQuality: FilterQuality.high,
                        ),

                        // الصورة والعنوان فوق انعكاس الماء
                        Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            ShaderMask(
                              blendMode: BlendMode.dstIn,
                              shaderCallback: (r) => const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.white,
                                  Colors.white,
                                  Colors.transparent,
                                ],
                                stops: [0, 0.22, 0.62, 1],
                              ).createShader(r),
                              child: Image.asset(
                                'assets/images/login_refinery.jpg',
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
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
                                          color: Colors.black54,
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      _thinLine(),
                                      Flexible(
                                        flex: 4,
                                        child: Text(
                                          widget.subtitle,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: kBronze,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      _thinLine(),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // البطاقة الزجاجية
                  FadeTransition(
                    opacity: _cardFade,
                    child: SlideTransition(
                      position: _cardSlide,
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.045),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: kBronze.withValues(alpha: 0.28),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x73000000),
                              blurRadius: 40,
                              offset: Offset(0, 20),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            widget.child,
                          ],
                        ),
                      ),
                    ),
                  ),

                  const Padding(
                    padding: EdgeInsets.only(bottom: 14, top: 4),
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
          ],
        ),
      ),
    );
  }
}