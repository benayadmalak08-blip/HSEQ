import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../l10n/strings.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _empNo = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _empNo.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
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

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('login.required') : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = AppLang.instance;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // زر اللغة
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: TextButton(
                onPressed: () => lang.set(lang.isArabic ? 'en' : 'ar'),
                child: Text(lang.isArabic ? 'English' : 'العربية'),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // الشعار
                        Text(
                          tr('app.name'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                            letterSpacing: 2,
                          ),
                        ),
                        Text(
                          tr('app.tagline'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                        const SizedBox(height: 40),
                        Text(
                          tr('login.welcome'),
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 20),

                        // الرقم الوظيفي
                        TextFormField(
                          controller: _empNo,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: tr('login.empno'),
                            hintText: tr('login.empno_ph'),
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                          validator: _required,
                        ),
                        const SizedBox(height: 14),

                        // كلمة المرور
                        TextFormField(
                          controller: _password,
                          obscureText: !_showPassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _busy ? null : _submit(),
                          decoration: InputDecoration(
                            labelText: tr('login.password'),
                            hintText: tr('login.password_ph'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined),
                              onPressed: () => setState(
                                      () => _showPassword = !_showPassword),
                            ),
                          ),
                          validator: _required,
                        ),

                        // رسالة الخطأ
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(
                                  color: theme.colorScheme.onErrorContainer),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),

                        // زر الدخول
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(_busy
                              ? tr('login.submitting')
                              : tr('login.submit')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}