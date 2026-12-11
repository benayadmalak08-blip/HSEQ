import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../l10n/strings.dart';

class ChangePasswordScreen extends StatefulWidget {
  /// true = أول دخول (إجباري، بدون رجوع)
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
        RegExp(r'[A-Za-z]').hasMatch(v) &&
        RegExp(r'[0-9]').hasMatch(v);
    return ok ? null : tr('change.policy');
  }

  String? _match(String? v) {
    if (v == null || v.isEmpty) return tr('login.required');
    return v == _new.text ? null : tr('change.mismatch');
  }

  Future<void> _submit() async {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('change.title')),
        automaticallyImplyLeading: !widget.forced,
        actions: [
          if (widget.forced)
            TextButton(
              onPressed: _busy ? null : () => Auth.instance.logout(),
              child: Text(tr('more.logout')),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.forced) ...[
                  Text(tr('change.subtitle'),
                      style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 20),
                ],
                TextFormField(
                  controller: _current,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: tr('change.current'),
                    prefixIcon: const Icon(Icons.lock_outline),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _new,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: tr('change.new'),
                    helperText: tr('change.policy'),
                    prefixIcon: const Icon(Icons.key_outlined),
                  ),
                  validator: _policy,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirm,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: tr('change.confirm'),
                    prefixIcon: const Icon(Icons.key_outlined),
                  ),
                  validator: _match,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_error!,
                        style: TextStyle(
                            color: theme.colorScheme.onErrorContainer)),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy
                      ? tr('change.submitting')
                      : tr('change.submit')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}