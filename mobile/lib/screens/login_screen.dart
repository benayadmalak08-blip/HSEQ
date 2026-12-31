import 'dart:ui' show ImageFilter;

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../l10n/strings.dart';
import 'forgot_password_screen.dart';
import 'support_screen.dart';

// ألوان الهوية (ذهبي هادئ أقل تشبّعًا)
const _bg = Color(0xFF0B0B0D);
const _bronze = Color(0xFFB69767);
const _bronzeHi = Color(0xFFCCAE75);
const _bronzeLo = Color(0xFF9E7F49);
const _bronzeInk = Color(0xFF231702); // نص الزر
const _red = Color(0xFFFF8A8F);

/// شاشة الدخول: صورة الحقل خلفية تغطي أعلى الشاشة، الشعار فوقها،
/// ثم «مرحبًا بعودتك» وبطاقة زجاجية شفافة كبيرة فيها الخانات.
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
  bool _inactive = false; // الحساب معطّل ← زر «طلب إعادة التفعيل»

  // حركة الدخول: الخلفية والشعار يظهروا، ثم البطاقة تطلع من تحت
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  late final Animation<double> _headFade = CurvedAnimation(
    parent: _enter,
    curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
  );
  late final Animation<Offset> _cardSlide = Tween(
    begin: const Offset(0, 0.4),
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
      _inactive = false;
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
      // الخادم يرجّع code بعد كلمة مرور صحيحة لحساب معطّل
      final data = e is DioException ? e.response?.data : null;
      _inactive = data is Map && data['code'] == 'account_inactive';
    }
    if (mounted) setState(() => _busy = false);
  }

  // «نسيت كلمة المرور»: رمز على بريد الموظف، وهو يختار كلمة جديدة
  void _forgot() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(employeeNo: _empNo.text.trim()),
      ),
    );
  }

  // «هل تواجه مشكلة؟»: طلب مساعدة لمدير النظام
  void _trouble({String? category}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SupportScreen(
          employeeNo: _empNo.text.trim(),
          category: category,
        ),
      ),
    );
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('login.required') : null;

  // خانات زجاجية شفافة، ذهبي عند الكتابة، أحمر عند الخطأ
  InputDecoration _field(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFA3A7B0), fontSize: 15),
      prefixIcon: Icon(icon, color: const Color(0xFFB4B7BF), size: 22),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.07),
      contentPadding: const EdgeInsets.symmetric(vertical: 20),
      border: border(Colors.white.withValues(alpha: 0.14)),
      enabledBorder: border(Colors.white.withValues(alpha: 0.14)),
      focusedBorder: border(_bronze, 1.4),
      errorBorder: border(const Color(0xFFD9353D)),
      focusedErrorBorder: border(const Color(0xFFD9353D), 1.4),
      errorStyle: const TextStyle(color: _red, fontSize: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = AppLang.instance;
    final imageH = MediaQuery.of(context).size.height * 0.48;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // ---------- صورة الحقل: خلفية من حافة الشاشة لحافتها ----------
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
                    // يُظهر العامل والهاتف ورأس المضخة في الهاتف العمودي
                    alignment: const Alignment(-0.55, 0),
                    filterQuality: FilterQuality.medium,
                  ),
                  // تعتيم أقوى فوق حتى يُقرأ الشعار والكلام فوق السماء الفاتحة،
                  // وذوبان في الخلفية تحت
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xCC000000),
                          Color(0x8C000000),
                          Color(0x4D000000),
                          _bg,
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
                              Align(
                                alignment: AlignmentDirectional.topEnd,
                                child: Padding(
                                  padding:
                                  const EdgeInsets.fromLTRB(12, 10, 12, 0),
                                  child: TextButton.icon(
                                    onPressed: () =>
                                        lang.set(lang.isArabic ? 'en' : 'ar'),
                                    icon: const Icon(Icons.language, size: 18),
                                    label: Text(
                                        lang.isArabic ? 'English' : 'العربية'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      backgroundColor:
                                      Colors.black.withValues(alpha: 0.35),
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
                                width: 170,
                                filterQuality: FilterQuality.high,
                              ),
                            ],
                          ),
                        ),

                        const Spacer(),

                        // «مرحبًا بعودتك» فوق البطاقة مباشرة
                        FadeTransition(
                          opacity: _headFade,
                          child: Text(
                            tr('login.welcome'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 16),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ---------- البطاقة الزجاجية الشفافة ----------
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
                                    child: _form(),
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

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // العنوان مع خوذة السلامة
          Row(
            children: [
              const Icon(Icons.engineering, color: _bronze, size: 28),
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
          const SizedBox(height: 22),

          // الرقم الوظيفي
          TextFormField(
            controller: _empNo,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            style: const TextStyle(color: Colors.white, fontSize: 15.5),
            cursorColor: _bronze,
            decoration: _field(tr('login.empno'), Icons.badge_outlined),
            validator: _required,
          ),
          const SizedBox(height: 14),

          // كلمة المرور
          TextFormField(
            controller: _password,
            obscureText: !_showPassword,
            textInputAction: TextInputAction.done,
            style: const TextStyle(color: Colors.white, fontSize: 15.5),
            cursorColor: _bronze,
            onFieldSubmitted: (_) => _busy ? null : _submit(),
            decoration: _field(
              tr('login.password'),
              Icons.lock_outline,
              suffix: IconButton(
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: const Color(0xFFB4B7BF),
                  size: 22,
                ),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
            validator: _required,
          ),

          // نسيت كلمة المرور؟ · هل تواجه مشكلة؟
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _busy ? null : () => _trouble(),
                style: TextButton.styleFrom(
                  foregroundColor: _bronzeHi,
                  padding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                ),
                child: Text(
                  tr('login.trouble'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _forgot,
                style: TextButton.styleFrom(
                  foregroundColor: _bronzeHi,
                  padding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                ),
                child: Text(
                  tr('login.forgot'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),

          // رسالة الخادم
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0x24D9353D),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x66D9353D)),
              ),
              child: Column(
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _red, fontSize: 13),
                  ),
                  if (_inactive) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _trouble(category: 'inactive'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFF1D9A8),
                        side: const BorderSide(color: _bronze),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(
                        tr('login.reactivate'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // زر الدخول: كلمة فقط بدون سهم
          _GoldButton(
            busy: _busy,
            label: tr('login.submit'),
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

/// زر بتدرّج ذهبي هادئ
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
                    : Text(
                  label,
                  style: const TextStyle(
                    color: _bronzeInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}