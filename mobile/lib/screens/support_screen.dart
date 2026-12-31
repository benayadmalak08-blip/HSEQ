import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/auth_layout.dart';
import '../core/ui.dart';
import '../l10n/strings.dart';

/// «هل تواجه مشكلة؟» — طلب مساعدة لمدير النظام من شاشة الدخول (بدون تسجيل دخول)
/// POST /support-requests { employee_no, category, message }  (حد: 3 طلبات في الساعة)
/// ما يطلبش كلمة المرور، والرد يوصل لبريد الموظف المسجّل في النظام.
class SupportScreen extends StatefulWidget {
  /// الرقم الوظيفي المكتوب في شاشة الدخول (إن وُجد)
  final String? employeeNo;

  /// نوع المشكلة جاهز (مثلًا inactive من زر «طلب إعادة التفعيل»)
  final String? category;

  const SupportScreen({super.key, this.employeeNo, this.category});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  static const _cats = ['inactive', 'email', 'login', 'other'];

  final _formKey = GlobalKey<FormState>();
  late final _empNo = TextEditingController(text: widget.employeeNo ?? '');
  final _message = TextEditingController();
  late String? _cat = widget.category;

  bool _busy = false;
  String? _error;
  String? _ref; // رقم الطلب بعد الإرسال

  @override
  void dispose() {
    _empNo.dispose();
    _message.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? tr('login.required') : null;

  String? _messageRule(String? v) {
    if (v == null || v.trim().isEmpty) return tr('login.required');
    return v.trim().length < 5 ? tr('support.msg_short') : null;
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final ok = _formKey.currentState!.validate();
    if (_cat == null) {
      setState(() => _error = tr('support.pick_cat'));
      return;
    }
    if (!ok) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await Api.dio.post('/support-requests', data: {
        'employee_no': _empNo.text.trim(),
        'category': _cat,
        'message': _message.text.trim(),
      });
      _ref = res.data['reference_no']?.toString();
    } catch (e) {
      _error = Api.isNetworkError(e)
          ? tr('login.error_generic')
          : Api.statusCode(e) == 429
              ? tr('support.too_many')
              : (Api.serverMessage(e) ?? tr('support.failed'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _catTile(String c) {
    final on = _cat == c;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _busy
          ? null
          : () => setState(() {
                _cat = c;
                _error = null;
              }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on
              ? kBronze.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: on ? kBronze : Colors.white.withValues(alpha: 0.14),
            width: on ? 1.4 : 1,
          ),
        ),
        child: Text(
          tr('support.cats.$c'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: on ? const Color(0xFFF1D9A8) : const Color(0xFFCDD1D9),
            fontSize: 13,
            height: 1.35,
            fontWeight: on ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 16),
        child: Text(s,
            style: const TextStyle(
                color: Color(0xFFCDD1D9),
                fontSize: 13,
                fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: tr('support.title'),
      subtitle: _ref == null ? tr('support.sub') : tr('support.done_title'),
      cardIcon: Icons.support_agent,
      cardTitle: tr('support.title'),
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
      child: _ref != null ? _done() : _form(),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الرقم الوظيفي
          TextFormField(
            controller: _empNo,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            style: const TextStyle(color: Colors.white),
            cursorColor: kBronze,
            decoration: darkField(tr('login.empno'), Icons.badge_outlined),
            validator: _required,
          ),

          // نوع المشكلة: 4 خيارات في عمودين
          _label(tr('support.cat')),
          Row(children: [
            Expanded(child: _catTile(_cats[0])),
            const SizedBox(width: 8),
            Expanded(child: _catTile(_cats[1])),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _catTile(_cats[2])),
            const SizedBox(width: 8),
            Expanded(child: _catTile(_cats[3])),
          ]),

          // الرسالة
          _label(tr('support.message')),
          TextFormField(
            controller: _message,
            minLines: 3,
            maxLines: 5,
            maxLength: 1000,
            style: const TextStyle(color: Colors.white),
            cursorColor: kBronze,
            decoration: darkField(tr('support.message_ph'), Icons.edit_note)
                .copyWith(
              counterStyle: const TextStyle(color: kMuted, fontSize: 11),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            ),
            validator: _messageRule,
          ),

          Row(
            children: [
              const Icon(Icons.lock_outline, color: kMuted, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(tr('support.no_password'),
                    style: const TextStyle(color: kMuted, fontSize: 12)),
              ),
            ],
          ),

          if (_error != null) ...[
            const SizedBox(height: 14),
            ErrorBox(_error!),
          ],
          const SizedBox(height: 20),
          GoldButton(busy: _busy, label: tr('support.send'), onPressed: _send),
        ],
      ),
    );
  }

  // بعد الإرسال: رقم الطلب
  Widget _done() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [kBronzeHi, kBronzeLo]),
            ),
            child: const Icon(Icons.check, color: kBronzeInk, size: 30),
          ),
        ),
        const SizedBox(height: 14),
        Text(tr('support.done_msg'),
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Color(0xFFCDD1D9), fontSize: 14, height: 1.5)),
        const SizedBox(height: 14),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: kBronze.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kBronze.withValues(alpha: 0.5)),
            ),
            child: Text(
              _ref!,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  color: Color(0xFFF1D9A8),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(tr('support.keep_ref'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, fontSize: 12)),
        const SizedBox(height: 20),
        GoldButton(
          label: tr('support.ok'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}