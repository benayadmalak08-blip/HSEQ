import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/appearance.dart';
import '../core/auth.dart';
import '../core/ui.dart';
import '../l10n/strings.dart';

/// الإعدادات ← تغيير البريد الإلكتروني (الموظف بنفسه)، نفس شكل «تغيير كلمة المرور»
/// 1) البريد الجديد + كلمة المرور الحالية ← POST /me/email/request (رمز للبريد الجديد)
/// 2) الرمز ← POST /me/email/confirm (يتغيّر البريد، ويوصل تنبيه للبريد القديم)
class ChangeEmailScreen extends StatefulWidget {
  const ChangeEmailScreen({super.key});

  @override
  State<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends State<ChangeEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false; // الخطوة 2
  bool _busy = false;
  bool _show = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('login.required') : null;

  String? _emailRule(String? v) {
    if (v == null || v.trim().isEmpty) return tr('login.required');
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
        ? null
        : tr('email.invalid');
  }

  String? _codeRule(String? v) {
    if (v == null || v.trim().isEmpty) return tr('login.required');
    return RegExp(r'^\d{6}$').hasMatch(v.trim()) ? null : tr('fp.code_rule');
  }

  Future<void> _run(Future<void> Function() call, {bool validate = true}) async {
    FocusScope.of(context).unfocus();
    if (validate && !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await call();
    } catch (e) {
      _error = Api.isNetworkError(e)
          ? tr('login.error_generic')
          : Api.statusCode(e) == 429
              ? tr('email.too_many')
              : (Api.serverMessage(e) ?? tr('change.error'));
    }
    if (mounted) setState(() => _busy = false);
  }

  // الخطوة 1: إرسال الرمز للبريد الجديد
  Future<void> _sendCode({bool validate = true}) => _run(() async {
        final res = await Api.dio.post('/me/email/request', data: {
          'email': _email.text.trim(),
          'password': _password.text,
        });
        _code.clear();
        _codeSent = true;
        _info = res.data['message']?.toString();
      }, validate: validate);

  // الخطوة 2: التأكيد بالرمز
  Future<void> _confirm() => _run(() async {
        final res = await Api.dio
            .post('/me/email/confirm', data: {'code': _code.text.trim()});
        Auth.instance.setEmail(res.data['email'].toString());
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('email.done'))));
        Navigator.of(context).pop();
      });

  InputDecoration _appField(Pal pal, String hint, IconData icon,
      {Widget? suffix}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: pal.muted, fontSize: 14),
      prefixIcon: Icon(icon, color: pal.muted, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: pal.dark
          ? Colors.white.withValues(alpha: 0.04)
          : const Color(0xFFF4F5F7),
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
      border: border(pal.border),
      enabledBorder: border(pal.border),
      disabledBorder: border(pal.border),
      focusedBorder: border(kBronze, 1.4),
      errorBorder: border(kErrLine),
      focusedErrorBorder: border(kErrLine, 1.4),
      errorStyle: const TextStyle(color: kErrLine, fontSize: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final current = Auth.instance.user?.email ?? '—';

    Widget label(String t) => Padding(
          padding: const EdgeInsetsDirectional.only(start: 2, bottom: 7),
          child: Text(
            t,
            style: TextStyle(
              color: pal.text,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            // رأس الصفحة: رجوع + العنوان في الوسط
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const BackButtonIcon(),
                    color: pal.text,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      tr('email.title'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: pal.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // سطر توضيحي
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                            _codeSent
                                ? Icons.mark_email_read_outlined
                                : Icons.shield_outlined,
                            color: pal.gold,
                            size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _codeSent ? (_info ?? '') : tr('email.hint'),
                            style: TextStyle(
                                color: pal.muted, fontSize: 13.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: pal.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: pal.border),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            label(tr('email.current')),
                            Text(
                              current,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                  color: pal.muted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 16),
                            label(tr('email.new')),
                            TextFormField(
                              controller: _email,
                              enabled: !_codeSent,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              style: TextStyle(color: pal.text),
                              cursorColor: kBronze,
                              decoration: _appField(pal, 'name@example.com',
                                  Icons.alternate_email_rounded),
                              validator: _emailRule,
                            ),
                            if (!_codeSent) ...[
                              const SizedBox(height: 14),
                              label(tr('change.current')),
                              TextFormField(
                                controller: _password,
                                obscureText: !_show,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _sendCode(),
                                style: TextStyle(color: pal.text),
                                cursorColor: kBronze,
                                decoration: _appField(
                                  pal,
                                  tr('change.current'),
                                  Icons.lock_outline,
                                  suffix: IconButton(
                                    icon: Icon(
                                      _show
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: pal.muted,
                                      size: 21,
                                    ),
                                    onPressed: () =>
                                        setState(() => _show = !_show),
                                  ),
                                ),
                                validator: _required,
                              ),
                            ] else ...[
                              const SizedBox(height: 14),
                              label(tr('fp.code')),
                              TextFormField(
                                controller: _code,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                textAlign: TextAlign.center,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _confirm(),
                                style: TextStyle(
                                    color: pal.text,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 6),
                                cursorColor: kBronze,
                                decoration: _appField(
                                        pal, '______', Icons.pin_outlined)
                                    .copyWith(counterText: ''),
                                validator: _codeRule,
                              ),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 14),
                              ErrorBox(_error!),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    GoldButton(
                      busy: _busy,
                      label: _codeSent ? tr('email.confirm') : tr('fp.send'),
                      onPressed: _codeSent ? _confirm : _sendCode,
                    ),
                    if (_codeSent) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // رجوع لتغيير البريد المكتوب
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                      _codeSent = false;
                                      _error = null;
                                      _info = null;
                                    }),
                            style: TextButton.styleFrom(
                                foregroundColor: pal.muted),
                            child: Text(tr('email.edit')),
                          ),
                          // ما وصلش؟ نفس البريد وكلمة المرور
                          TextButton(
                            onPressed:
                                _busy ? null : () => _sendCode(validate: false),
                            style: TextButton.styleFrom(
                                foregroundColor: kBronze),
                            child: Text(tr('fp.resend')),
                          ),
                        ],
                      ),
                    ],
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