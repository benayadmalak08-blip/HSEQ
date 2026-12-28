import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/lookups.dart';
import '../../core/quality.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import 'quality_parts.dart';

/// UC-31: تسجيل حالة عدم مطابقة من التدقيق الذي ظهرت فيه (الربط تلقائي).
/// ومع edit: تصحيح الحالة المُرجَعة وإعادة إرسالها.
/// يرجع الحالة المحفوظة (Ncr) عند النجاح.
class NcrFormScreen extends StatefulWidget {
  final int auditId;
  final String auditRef;
  final Ncr? edit;

  const NcrFormScreen({super.key, required this.auditId, required this.auditRef, this.edit});

  @override
  State<NcrFormScreen> createState() => _NcrFormScreenState();
}

class _NcrFormScreenState extends State<NcrFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.edit?.title ?? '');
  late final _desc = TextEditingController(text: widget.edit?.description ?? '');
  late final _action = TextEditingController(text: widget.edit?.correctiveAction ?? '');
  late final _preventive = TextEditingController(text: widget.edit?.preventiveAction ?? '');
  late int? _dept = widget.edit?.departmentId;
  late DateTime? _ncDate = widget.edit?.ncDate ?? DateTime.now();
  late DateTime? _due = widget.edit?.dueDate;

  List<LookupItem> _depts = const [];
  bool _loadingLists = true;
  bool _tried = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLists();
  }

  Future<void> _loadLists() async {
    try {
      final l = await Lookups.load();
      if (mounted) setState(() => _depts = l.departments);
    } catch (e) {
      if (mounted) setState(() => _error = Api.serverMessage(e) ?? tr('qa.need_net'));
    } finally {
      if (mounted) setState(() => _loadingLists = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _action.dispose();
    _preventive.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? initial, {DateTime? first, DateTime? last}) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: first ?? DateTime(now.year - 2),
      lastDate: last ?? DateTime(now.year + 3),
    );
  }

  Future<void> _submit() async {
    setState(() {
      _tried = true;
      _error = null;
    });
    final ok = _form.currentState!.validate();
    if (!ok || _ncDate == null || _dept == null) return;

    setState(() => _sending = true);
    try {
      final n = await Quality.saveNcr(
        id: widget.edit?.id,
        auditId: widget.auditId,
        title: _title.text,
        description: _desc.text,
        correctiveAction: _action.text,
        preventiveAction: _preventive.text,
        departmentId: _dept!,
        ncDate: _ncDate!,
        dueDate: _due,
      );
      if (mounted) Navigator.pop(context, n);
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
              title: edit == null ? tr('qa.new_ncr') : tr('qa.fix_ncr'),
              subtitle: edit?.referenceNo ?? widget.auditRef,
            ),
            Expanded(
              child: _loadingLists
                  ? Center(child: CircularProgressIndicator(color: pal.gold))
                  : Form(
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
                          // مرتبطة بالتدقيق تلقائيًا (UC-31 خطوة 2)
                          QBanner(
                            color: pal.gold,
                            icon: Icons.link_rounded,
                            title: '${tr('qa.from_audit')}: ${widget.auditRef}',
                          ),
                          TextInput(
                            label: tr('qa.ncr_title'),
                            controller: _title,
                            required: true,
                            maxLength: 255,
                            validator: requiredText,
                            onChanged: (_) {},
                          ),
                          const SizedBox(height: 8),
                          TextInput(
                            label: tr('qa.ncr_desc'),
                            controller: _desc,
                            required: true,
                            maxLines: null,
                            maxLength: 5000,
                            validator: requiredText,
                            onChanged: (_) {},
                          ),
                          const SizedBox(height: 8),
                          TextInput(
                            label: tr('qa.corrective'),
                            controller: _action,
                            required: true,
                            maxLines: null,
                            maxLength: 5000,
                            validator: requiredText,
                            onChanged: (_) {},
                          ),
                          const SizedBox(height: 8),
                          // اختياري: ما يُفعل لمنع تكرار الحالة (MOG-HSEQ-P-030)
                          TextInput(
                            label: tr('qa.preventive'),
                            controller: _preventive,
                            maxLines: null,
                            maxLength: 5000,
                            onChanged: (_) {},
                          ),
                          const SizedBox(height: 8),
                          PickField(
                            label: tr('qa.department'),
                            items: _depts,
                            value: _dept,
                            required: true,
                            onChanged: (v) => setState(() => _dept = v),
                          ),
                          const SizedBox(height: 16),
                          TapField(
                            label: tr('qa.nc_date'),
                            value: qDate(_ncDate),
                            icon: Icons.event_rounded,
                            onTap: () async {
                              final d = await _pick(_ncDate, last: DateTime.now());
                              if (d != null) {
                                setState(() {
                                  _ncDate = d;
                                  if (_due != null && _due!.isBefore(d)) _due = null;
                                });
                              }
                            },
                            error: _tried && _ncDate == null ? tr('common.required') : null,
                          ),
                          const SizedBox(height: 16),

                          // موعد الإقفال: اختياري (بدونه لا تدخل الحالة في متابعة التأخير، BR-07)
                          FieldLabel(tr('qa.due_date')),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () async {
                                    final d = await _pick(_due ?? _ncDate, first: _ncDate);
                                    if (d != null) setState(() => _due = d);
                                  },
                                  child: InputDecorator(
                                    decoration: fieldDecoration(pal),
                                    child: Row(
                                      children: [
                                        Icon(Icons.flag_outlined, color: pal.gold, size: 18),
                                        const SizedBox(width: 8),
                                        Text(
                                          _due == null ? tr('qa.no_due') : qDate(_due),
                                          style: TextStyle(
                                            color: _due == null ? pal.muted : pal.text,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_due != null)
                                IconButton(
                                  onPressed: () => setState(() => _due = null),
                                  icon: Icon(Icons.close_rounded, color: pal.muted),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tr('qa.due_note'),
                            style: TextStyle(color: pal.muted, fontSize: 12, height: 1.4),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            ErrorBox(_error!),
                          ],
                          const SizedBox(height: 18),
                          GoldButton(
                            label: edit == null ? tr('qa.send_ncr') : tr('qa.resend'),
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