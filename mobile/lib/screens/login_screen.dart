import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../l10n/strings.dart';

// ألوان لوحة الويب (Login.css)
const _bronze = Color(0xFFCF9D4E); // ذهبي هادئ
const _bronzeHi = Color(0xFFE7B65A);
const _bronzeLo = Color(0xFFB8862F);
const _bronzeInk = Color(0xFF231702); // نص الزر
const _red = Color(0xFFFF8A8F);

/// شاشة الدخول (مثل التصميم المعتمد، بذهبي أهدأ):
/// الشعار ← صورة المصفاة الليلية بعرض الشاشة ← «مرحبًا بعودتك» فوق انعكاس الماء
/// ← بطاقة زجاجية داكنة فيها الخانات وزر ذهبي.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _empNo = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  // حركة الدخول: الشعار والصورة يظهروا، ثم البطاقة تطلع من تحت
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
    _empNo.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Auth.instance.login(_empNo.text, _password.text);
      // الانتقال للشاشة التالية يتم تلقائيًا من main.dart
    } on NotSiteRoleException {
      _error = tr('login.not_site_role');
    } catch (e) {
      _error = Api.isNetworkError(e)
          ? tr('login.error_generic')
          : (Api.serverMessage(e) ?? tr('login.error_generic'));
    }
    if (mounted) setState(() => _busy = false);
  }

  // شاشة استعادة كلمة المرور تُبنى في الخطوة الجاية
  void _forgot() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('common.soon'))),
    );
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('login.required') : null;

  // خانات داكنة شفافة مثل الويب، ذهبي عند الكتابة، أحمر عند الخطأ
  InputDecoration _field(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF8A8E98), fontSize: 14),
      prefixIcon: Icon(icon, color: const Color(0xFF9A9CA4), size: 22),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      contentPadding: const EdgeInsets.symmetric(vertical: 18),
      border: border(Colors.white.withValues(alpha: 0.10)),
      enabledBorder: border(Colors.white.withValues(alpha: 0.10)),
      focusedBorder: border(_bronze, 1.4),
      errorBorder: border(const Color(0xFFD9353D)),
      focusedErrorBorder: border(const Color(0xFFD9353D), 1.4),
      errorStyle: const TextStyle(color: _red, fontSize: 12),
    );
  }

  // خط رفيع بجانب «السلامة أولًا»
  Widget _thinLine() => Expanded(
    child: Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: _bronze.withValues(alpha: 0.35),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lang = AppLang.instance;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0D),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                  // ---------- اللغة + الشعار + الصورة + الترحيب ----------
                  FadeTransition(
                    opacity: _headFade,
                    child: Column(
                      children: [
                        Align(
                          alignment: AlignmentDirectional.topEnd,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                            child: TextButton.icon(
                              onPressed: () =>
                                  lang.set(lang.isArabic ? 'en' : 'ar'),
                              icon: const Icon(Icons.language, size: 18),
                              label:
                              Text(lang.isArabic ? 'English' : 'العربية'),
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
                          ),
                        ),
                        const SizedBox(height: 6),
                        Image.asset(
                          'assets/images/logo_full_dark.png',
                          width: 250,
                          filterQuality: FilterQuality.high,
                        ),

                        // الصورة بعرض الشاشة، حوافها فوق وتحت تذوب في الخلفية،
                        // والترحيب فوق انعكاس الماء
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
                                    tr('login.welcome'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 30,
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
                                      Text(
                                        tr('app.tagline'),
                                        style: const TextStyle(
                                          color: _bronze,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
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

                  // ---------- البطاقة الزجاجية ----------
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
                          // حدّ ذهبي خفيف بدل التوهّج القوي
                          border: Border.all(
                            color: _bronze.withValues(alpha: 0.28),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x73000000),
                              blurRadius: 40,
                              offset: Offset(0, 20),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // العنوان مع خوذة السلامة
                              Row(
                                children: [
                                  const Icon(Icons.engineering,
                                      color: _bronze, size: 30),
                                  const SizedBox(width: 10),
                                  Text(
                                    tr('login.title'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),

                              // الرقم الوظيفي
                              TextFormField(
                                controller: _empNo,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(color: Colors.white),
                                cursorColor: _bronze,
                                decoration: _field(
                                  tr('login.empno'),
                                  Icons.badge_outlined,
                                ),
                                validator: _required,
                              ),
                              const SizedBox(height: 14),

                              // كلمة المرور
                              TextFormField(
                                controller: _password,
                                obscureText: !_showPassword,
                                textInputAction: TextInputAction.done,
                                style: const TextStyle(color: Colors.white),
                                cursorColor: _bronze,
                                onFieldSubmitted: (_) =>
                                _busy ? null : _submit(),
                                decoration: _field(
                                  tr('login.password'),
                                  Icons.lock_outline,
                                  suffix: IconButton(
                                    icon: Icon(
                                      _showPassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: const Color(0xFF9A9CA4),
                                      size: 22,
                                    ),
                                    onPressed: () => setState(
                                            () => _showPassword = !_showPassword),
                                  ),
                                ),
                                validator: _required,
                              ),

                              // نسيت كلمة المرور؟
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton(
                                  onPressed: _busy ? null : _forgot,
                                  style: TextButton.styleFrom(
                                    foregroundColor: _bronze,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 10),
                                  ),
                                  child: Text(
                                    tr('login.forgot'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),

                              // رسالة الخادم (نفس شكل الويب)
                              if (_error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: const Color(0x24D9353D),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: const Color(0x66D9353D)),
                                  ),
                                  child: Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: _red, fontSize: 13),
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],

                              // زر الدخول بتدرّج ذهبي (نفس الويب)
                              _GoldButton(
                                busy: _busy,
                                label: tr('login.submit'),
                                onPressed: _submit,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // نفس تذييل الويب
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

/// زر بتدرّج ذهبي وسهم داخل دائرة داكنة
class _GoldButton extends StatelessWidget {
  final bool busy;
  final String label;
  final VoidCallback onPressed;

  const _GoldButton({
    required this.busy,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: busy ? 0.6 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_bronzeHi, _bronzeLo],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _bronze.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: busy ? null : onPressed,
            child: SizedBox(
              height: 56,
              child: Center(
                child: busy
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: _bronzeInk,
                  ),
                )
                    : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: _bronzeInk,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: _bronzeInk,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_forward,
                          color: _bronzeHi, size: 16),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}