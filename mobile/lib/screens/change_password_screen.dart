import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/appearance.dart';
import '../core/auth.dart';
import '../core/auth_layout.dart';
import '../core/ui.dart';
import '../l10n/strings.dart';

/// تغيير كلمة المرور، بنفس شكل شاشة الدخول.
/// الخطأ يظهر تحت الخانة فقط لما يصير.
/// forced = أول دخول: إجباري، بدون رجوع، وفيه زر خروج.
class ChangePasswordScreen extends StatefulWidget {
  final bool forced;

  const ChangePasswordScreen({super.key, this.forced = false});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.isEmpty) ? tr('login.required') : null;

  // نفس قاعدة الخادم: 8 أحرف على الأقل، حروف وأرقام
  String? _policy(String? v) {
    if (v == null || v.isEmpty) return tr('login.required');
    final ok = v.length >= 8 &&
        RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(v) &&
        RegExp(r'[0-9]').hasMatch(v);
    return ok ? null : tr('change.policy');
  }

  String? _match(String? v) {
    if (v == null || v.isEmpty) return tr('login.required');
    return v == _new.text ? null : tr('change.mismatch');
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Auth.instance.changePassword(
        _current.text,
        _new.text,
        _confirm.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('change.done'))));
      // من «المزيد»: نرجع. في أول دخول: main.dart ينقل للرئيسية وحده.
      if (!widget.forced) Navigator.of(context).pop();
    } catch (e) {
      _error = Api.isNetworkError(e)
          ? tr('login.error_generic')
          : (Api.serverMessage(e) ?? tr('change.error'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _eye() => IconButton(
    icon: Icon(
      _show ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      color: kMuted,
      size: 22,
    ),
    onPressed: () => setState(() => _show = !_show),
  );

  TextFormField _pw(
      TextEditingController c,
      String hint,
      String? Function(String?) validator, {
        Widget? suffix,
        TextInputAction action = TextInputAction.next,
      }) =>
      TextFormField(
        controller: c,
        obscureText: !_show,
        textInputAction: action,
        style: const TextStyle(color: Colors.white),
        cursorColor: kBronze,
        decoration: darkField(hint, Icons.lock_outline, suffix: suffix),
        validator: validator,
        onFieldSubmitted:
        action == TextInputAction.done ? (_) => _submit() : null,
      );

  // الخانات حسب المظهر (للصفحة داخل التطبيق)
  InputDecoration _appField(Pal pal, String hint, {Widget? suffix}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: pal.muted, fontSize: 14),
      prefixIcon: Icon(Icons.lock_outline, color: pal.muted, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: pal.dark
          ? Colors.white.withValues(alpha: 0.04)
          : const Color(0xFFF4F5F7),
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
      border: border(pal.border),
      enabledBorder: border(pal.border),
      focusedBorder: border(kBronze, 1.4),
      errorBorder: border(kErrLine),
      focusedErrorBorder: border(kErrLine, 1.4),
      errorStyle: const TextStyle(color: kErrLine, fontSize: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.forced ? _firstTime() : _inApp(context);
  }

  // أول دخول: بنفس شكل شاشة الدخول (واجهة الهوية)
  Widget _firstTime() {
    return AuthLayout(
      title: tr('change.title'),
      subtitle: tr('change.first_time'),
      cardIcon: Icons.lock_reset,
      cardTitle: tr('change.card_title'),
      leading: TextButton.icon(
        onPressed: _busy ? null : () => Auth.instance.logout(),
        icon: const Icon(Icons.logout, size: 18),
        label: Text(tr('more.logout')),
        style: TextButton.styleFrom(foregroundColor: kMuted),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pw(_current, tr('change.current'), _required),
            const SizedBox(height: 14),
            _pw(_new, tr('change.new'), _policy, suffix: _eye()),
            const SizedBox(height: 14),
            _pw(_confirm, tr('change.confirm'), _match,
                action: TextInputAction.done),
            if (_error != null) ...[
              const SizedBox(height: 14),
              ErrorBox(_error!),
            ],
            const SizedBox(height: 20),
            GoldButton(
              busy: _busy,
              label: tr('change.submit'),
              onPressed: _submit,
              arrow: true,
            ),
          ],
        ),
      ),
    );
  }

  // من «المزيد»: صفحة عادية من صفحات التطبيق (نفس رأس الصفحات وألوان المظهر)
  Widget _inApp(BuildContext context) {
    final pal = Pal.of(context);

    TextFormField field(
        TextEditingController c,
        String hint,
        String? Function(String?) validator, {
          Widget? suffix,
          bool last = false,
        }) =>
        TextFormField(
          controller: c,
          obscureText: !_show,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onFieldSubmitted: last ? (_) => _submit() : null,
          style: TextStyle(color: pal.text),
          cursorColor: kBronze,
          decoration: _appField(pal, hint, suffix: suffix),
          validator: validator,
        );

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
            // رأس الصفحة: رجوع + العنوان في الوسط (مثل صفحات التطبيق)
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
                      tr('change.title'),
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
                    // سطر توضيحي صغير بأيقونة
                    Row(
                      children: [
                        Icon(Icons.shield_outlined, color: pal.gold, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr('change.keep_safe'),
                            style: TextStyle(color: pal.muted, fontSize: 13.5),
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
                            label(tr('change.current')),
                            field(_current, tr('change.current'), _required),
                            const SizedBox(height: 14),
                            label(tr('change.new')),
                            field(
                              _new,
                              tr('change.new'),
                              _policy,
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
                            const SizedBox(height: 14),
                            label(tr('change.confirm')),
                            field(_confirm, tr('change.confirm'), _match,
                                last: true),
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
                      label: tr('change.submit'),
                      onPressed: _submit,
                    ),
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