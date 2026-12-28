import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/quality.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import 'quality_parts.dart';

/// UC-19: تسجيل تدقيق وإرساله لمنسق الجودة.
/// ومع edit: تصحيح التدقيق المُرجَع وإعادة إرساله.
/// يرجع التدقيق المحفوظ (Audit) عند النجاح.
class AuditFormScreen extends StatefulWidget {
  final Audit? edit;

  const AuditFormScreen({super.key, this.edit});

  @override
  State<AuditFormScreen> createState() => _AuditFormScreenState();
}

class _AuditFormScreenState extends State<AuditFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _topic = TextEditingController(text: widget.edit?.topic ?? '');
  late final _team = TextEditingController(text: widget.edit?.team ?? '');
  late final _result = TextEditingController(text: widget.edit?.result ?? '');
  late String _type = widget.edit?.type ?? 'Internal';
  late String? _discipline = widget.edit?.discipline;
  late String _auditee = widget.edit?.auditee ?? 'Company';
  late DateTime? _date = widget.edit?.auditDate;
  bool _tried = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _topic.dispose();
    _team.dispose();
    _result.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: now, // التدقيق تم فعلًا
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _submit() async {
    setState(() {
      _tried = true;
      _error = null;
    });
    final ok = _form.currentState!.validate();
    if (!ok || _date == null || _discipline == null) return;

    setState(() => _sending = true);
    try {
      final a = await Quality.saveAudit(
        id: widget.edit?.id,
        type: _type,
        discipline: _discipline!,
        auditee: _auditee,
        topic: _topic.text,
        team: _team.text,
        date: _date!,
        result: _result.text,
      );
      if (mounted) Navigator.pop(context, a);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = Api.isNetworkError(e)
          ? tr('qa.need_net')
          : (Api.serverMessage(e) ?? tr('login.error_generic')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final edit = widget.edit;

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            QHeader(
              title: edit == null ? tr('qa.new_audit') : tr('qa.fix_audit'),
              subtitle: edit?.referenceNo,
            ),
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    if (edit?.returnReason != null)
                      QBanner(
                        color: qOrange,
                        icon: Icons.undo_rounded,
                        title: tr('qa.returned_title'),
                        text: edit!.returnReason,
                      ),

                    // النوع: داخلي أو خارجي
                    FieldLabel(tr('qa.audit_type'), required: true),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceBox(
                            selected: _type == 'Internal',
                            label: tr('qa.type.Internal'),
                            icon: Icons.apartment_rounded,
                            onTap: () => setState(() => _type = 'Internal'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceBox(
                            selected: _type == 'External',
                            label: tr('qa.type.External'),
                            icon: Icons.public_rounded,
                            onTap: () => setState(() => _type = 'External'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // مجال التدقيق
                    FieldLabel(tr('qa.discipline'), required: true),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in qDisciplines)
                          ChoiceChip(
                            label: Text(tr('qa.disc.$d')),
                            selected: _discipline == d,
                            onSelected: (_) => setState(() => _discipline = d),
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              color: _discipline == d ? kBronzeInk : pal.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                            selectedColor: kBronze,
                            backgroundColor: pal.surface,
                            side: BorderSide(
                              color: _discipline == d
                                  ? kBronze
                                  : (_tried && _discipline == null ? kErrLine : pal.border),
                            ),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                      ],
                    ),
                    if (_tried && _discipline == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(tr('common.required'),
                            style: const TextStyle(color: kErrLine, fontSize: 12.5)),
                      ),
                    const SizedBox(height: 16),

                    // الجهة المدقَّقة: الشركة أو المقاول
                    FieldLabel(tr('qa.auditee'), required: true),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceBox(
                            selected: _auditee == 'Company',
                            label: tr('qa.auditee.Company'),
                            icon: Icons.business_rounded,
                            onTap: () => setState(() => _auditee = 'Company'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceBox(
                            selected: _auditee == 'Contractor',
                            label: tr('qa.auditee.Contractor'),
                            icon: Icons.engineering_rounded,
                            onTap: () => setState(() => _auditee = 'Contractor'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    TextInput(
                      label: tr('qa.topic'),
                      controller: _topic,
                      required: true,
                      maxLength: 255,
                      validator: requiredText,
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 8),
                    TextInput(
                      label: tr('qa.team'),
                      controller: _team,
                      required: true,
                      maxLength: 255,
                      validator: requiredText,
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 8),
                    TapField(
                      label: tr('qa.audit_date'),
                      value: _date == null ? tr('report.choose') : qDate(_date),
                      icon: Icons.event_rounded,
                      onTap: _pickDate,
                      error: _tried && _date == null ? tr('common.required') : null,
                    ),
                    const SizedBox(height: 16),
                    TextInput(
                      label: tr('qa.result'),
                      controller: _result,
                      required: true,
                      maxLines: null,
                      maxLength: 5000,
                      validator: requiredText,
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr('qa.audit_send_note'),
                      style: TextStyle(color: pal.muted, fontSize: 12.5, height: 1.4),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      ErrorBox(_error!),
                    ],
                    const SizedBox(height: 18),
                    GoldButton(
                      label: edit == null ? tr('qa.send_audit') : tr('qa.resend'),
                      busy: _sending,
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