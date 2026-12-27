import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/auth_layout.dart';
import '../core/ui.dart';
import '../l10n/strings.dart';

/// «نسيت كلمة المرور»: الموظف يسترجعها بنفسه برمز على بريده
/// 1) الرقم الوظيفي ← POST /forgot-password (يبعت رمزًا من 6 أرقام، صالح 15 دقيقة)
/// 2) الرمز + كلمة المرور الجديدة ← POST /reset-password
class ForgotPasswordScreen extends StatefulWidget {
  /// الرقم الوظيفي المكتوب في شاشة الدخول (إن وُجد)
  final String? employeeNo;

  const ForgotPasswordScreen({super.key, this.employeeNo});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _empNo = TextEditingController(text: widget.employeeNo ?? '');
  final _code = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _codeSent = false; // الخطوة 2
  bool _busy = false;
  bool _show = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _empNo.dispose();
    _code.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('login.required') : null;

  String? _codeRule(String? v) {
    if (v == null || v.trim().isEmpty) return tr('login.required');
    return RegExp(r'^\d{6}$').hasMatch(v.trim()) ? null : tr('fp.code_rule');
  }

  // نفس قاعدة الخادم: 8 أحرف على الأقل، حروف وأرقام
  String? _policy(String? v) {
    if (v == null || v.isEmpty) return tr('login.required');
    final ok = v.length >= 8 &&
        RegExp(r'[A-Za-z]').hasMatch(v) &&
        RegExp(r'[0-9]').hasMatch(v);
    return ok ? null : tr('change.policy');
  }

  String? _match(String? v) {
    if (v == null || v.isEmpty) return tr('login.required');
    return v == _new.text ? null : tr('change.mismatch');
  }

  Future<void> _run(Future<void> Function() call) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await call();
    } catch (e) {
      _error = Api.isNetworkError(e)
          ? tr('login.error_generic')
          : (Api.serverMessage(e) ?? tr('fp.error'));
    }
    if (mounted) setState(() => _busy = false);
  }

  // الخطوة 1: إرسال الرمز
  Future<void> _sendCode() => _run(() async {
        await Api.dio.post('/forgot-password',
            data: {'employee_no': _empNo.text.trim()});
        // رد موحّد دائمًا: لا يكشف هل الرقم موجود
        setState(() {
          _codeSent = true;
          _info = tr('fp.sent');
        });
      });

  // الخطوة 2: الرمز + الكلمة الجديدة
  Future<void> _reset() => _run(() async {
        await Api.dio.post('/reset-password', data: {
          'employee_no': _empNo.text.trim(),
          'code': _code.text.trim(),
          'password': _new.text,
          'password_confirmation': _confirm.text,
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('fp.done'))));
        Navigator.of(context).pop(); // يرجع لشاشة الدخول
      });

  Widget _eye() => IconButton(
        icon: Icon(
          _show ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: kMuted,
          size: 22,
        ),
        onPressed: () => setState(() => _show = !_show),
      );

  TextFormField _field(
    TextEditingController c,
    String hint,
    IconData icon,
    String? Function(String?) validator, {
    bool secret = false,
    bool number = false,
    Widget? suffix,
    bool done = false,
    VoidCallback? onDone,
  }) =>
      TextFormField(
        controller: c,
        obscureText: secret && !_show,
        keyboardType: number ? TextInputType.number : null,
        textInputAction: done ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: done && onDone != null ? (_) => onDone() : null,
        style: const TextStyle(color: Colors.white),
        cursorColor: kBronze,
        decoration: darkField(hint, icon, suffix: suffix),
        validator: validator,
      );

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: tr('fp.title'),
      subtitle: _codeSent ? tr('fp.step2') : tr('fp.step1'),
      cardIcon: Icons.lock_reset,
      cardTitle: tr('login.forgot'),
      leading: TextButton.icon(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        icon: const BackButtonIcon(),
        label: Text(tr('fp.back')),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.black.withValues(alpha: 0.35),
          shape: const StadiumBorder(),
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // الرقم الوظيفي (يُقفل بعد إرسال الرمز)
            TextFormField(
              controller: _empNo,
              enabled: !_codeSent,
              keyboardType: TextInputType.number,
              textInputAction:
                  _codeSent ? TextInputAction.next : TextInputAction.done,
              onFieldSubmitted: _codeSent ? null : (_) => _sendCode(),
              style: const TextStyle(color: Colors.white),
              cursorColor: kBronze,
              decoration: darkField(tr('login.empno'), Icons.badge_outlined),
              validator: _required,
            ),

            if (_codeSent) ...[
              if (_info != null) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.mark_email_read_outlined,
                        color: kBronze, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_info!,
                          style: const TextStyle(
                              color: Color(0xFFCDD1D9),
                              fontSize: 13,
                              height: 1.4)),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              _field(_code, tr('fp.code'), Icons.pin_outlined, _codeRule,
                  number: true),
              const SizedBox(height: 14),
              _field(_new, tr('change.new'), Icons.lock_outline, _policy,
                  secret: true, suffix: _eye()),
              const SizedBox(height: 14),
              _field(_confirm, tr('change.confirm'), Icons.lock_outline, _match,
                  secret: true, done: true, onDone: _reset),
            ],

            if (_error != null) ...[
              const SizedBox(height: 14),
              ErrorBox(_error!),
            ],
            const SizedBox(height: 20),
            GoldButton(
              busy: _busy,
              label: _codeSent ? tr('fp.reset') : tr('fp.send'),
              onPressed: _codeSent ? _reset : _sendCode,
            ),

            // ما وصلش الرمز؟ إعادة الإرسال
            if (_codeSent)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _codeSent = false;
                          _info = null;
                          _error = null;
                          _code.clear();
                        }),
                style: TextButton.styleFrom(foregroundColor: kBronze),
                child: Text(tr('fp.resend')),
              ),
          ],
        ),
      ),
    );
  }
}