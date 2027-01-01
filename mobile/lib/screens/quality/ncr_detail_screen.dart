import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/my_cases.dart';
import '../../core/quality.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';
import '../threads/thread_views.dart';
import 'audit_detail_screen.dart';
import 'ncr_form_screen.dart';
import 'quality_parts.dart';

/// UC-55: تفاصيل حالة عدم المطابقة، والتدقيق الذي ظهرت فيه، ومسارها ومحادثتها.
/// منها: تصحيح المُرجَعة، وإقفال الإجراء بعد الاعتماد (UC-30).
class NcrDetailScreen extends StatefulWidget {
  final int id;
  final String referenceNo;

  const NcrDetailScreen({super.key, required this.id, required this.referenceNo});

  @override
  State<NcrDetailScreen> createState() => _NcrDetailScreenState();
}

class _NcrDetailScreenState extends State<NcrDetailScreen> {
  Ncr? _n;
  String? _error;
  bool _loading = true;
  int _threadKey = 0; // يتجدد المسار والمحادثة بعد أي تغيير

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final n = await Quality.ncr(widget.id);
      if (mounted) setState(() => _n = n);
    } catch (e) {
      if (mounted) setState(() => _error = Api.serverMessage(e) ?? tr('thread.load_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changed(Ncr n) => setState(() {
        _n = n;
        _threadKey++;
      });

  Future<void> _fix() async {
    final n = _n;
    if (n == null) return;
    final saved = await Navigator.of(context).push<Ncr>(
      MaterialPageRoute(
        builder: (_) => NcrFormScreen(auditId: n.auditId, auditRef: n.auditRef, edit: n),
      ),
    );
    if (saved != null && mounted) {
      _changed(saved);
      qSnack(context, tr('qa.resent_ok'));
    }
  }

  Future<void> _close() async {
    final n = _n;
    if (n == null) return;
    final pal = Pal.of(context);
    final closed = await showModalBottomSheet<Ncr>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _CloseSheet(ncr: n),
    );
    if (closed != null && mounted) {
      _changed(closed);
      qSnack(context, tr('qa.closed_ok'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final n = _n;

    Widget? bottom;
    if (n != null && n.editable) {
      bottom = QBottomButton(label: tr('qa.fix_resend'), icon: Icons.edit_note_rounded, onPressed: _fix);
    } else if (n != null && n.canClose) {
      bottom = QBottomButton(label: tr('qa.close_action'), icon: Icons.task_alt_rounded, onPressed: _close);
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: pal.bg,
        bottomNavigationBar: bottom,
        body: SafeArea(
          child: Column(
            children: [
              QHeader(
                title: n?.referenceNo ?? widget.referenceNo,
                subtitle: n == null ? null : '${tr('qa.ncr')} · ${tr('qa.stage.${n.stage}')}',
              ),
              TabBar(
                labelColor: pal.gold,
                unselectedLabelColor: pal.muted,
                indicatorColor: pal.gold,
                indicatorWeight: 2.5,
                dividerColor: pal.border,
                labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                tabs: [
                  Tab(text: tr('qa.tab_ncr')),
                  Tab(text: tr('weekly.tab_path')),
                  Tab(text: tr('weekly.tab_chat')),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _body(pal),
                    PathView(key: ValueKey('npath$_threadKey'), type: 'nonconformity', id: widget.id),
                    ChatView(key: ValueKey('nchat$_threadKey'), type: 'nonconformity', id: widget.id),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(Pal pal) {
    final n = _n;
    if (_loading && n == null) {
      return Center(child: CircularProgressIndicator(color: pal.gold));
    }
    if (n == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          QBanner(color: qRed, icon: Icons.error_outline_rounded, title: _error ?? tr('thread.load_error')),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(tr('common.retry')),
          ),
        ],
      );
    }

    final closed = n.stage == 'Closed';

    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (n.returned)
            QBanner(color: qOrange, icon: Icons.undo_rounded, title: tr('qa.returned_title'), text: n.returnReason),
          if (n.canClose)
            QBanner(
              color: n.isLate ? qRed : pal.gold,
              icon: n.isLate ? Icons.schedule_rounded : Icons.task_alt_rounded,
              title: n.isLate ? tr('qa.late_banner') : tr('qa.to_close_banner'),
              text: tr('qa.to_close_note'),
            )
          else if (n.isLate)
            QBanner(color: qRed, icon: Icons.schedule_rounded, title: tr('qa.late_banner')),

             QSection(title: tr('qa.ncr_data'), rows: [
            (tr('qa.ncr_title'), n.title),
            (tr('qa.classification'), n.classification == null ? null : tr('qa.class.${n.classification}')),
            (tr('qa.location'), n.location),
            (tr('qa.equipment'), n.equipmentTag),
            (tr('qa.ncr_desc'), n.description),
            (tr('qa.corrective'), n.correctiveAction),
            (tr('qa.preventive'), n.preventiveAction),
            (tr('qa.department'), n.department),
            (tr('qa.nc_date'), qDate(n.ncDate)),
            (tr('qa.due_date'), n.dueDate == null ? tr('qa.no_due') : qDate(n.dueDate)),
          ]),
          // التدقيق الذي ظهرت فيه
          QTitle(tr('qa.from_audit')),
          QCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AuditDetailScreen(id: n.auditId, referenceNo: n.auditRef),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_outlined, color: pal.gold, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.auditRef,
                          style: TextStyle(color: pal.text, fontSize: 13.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('${tr('qa.type.${n.auditType}')} · ${n.auditTopic}',
                          style: TextStyle(color: pal.muted, fontSize: 13)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: pal.muted, size: 22),
              ],
            ),
          ),

          // الإقفال (UC-30)
          if (closed) ...[
            QSection(title: tr('qa.closure'), rows: [
              (tr('qa.what_done'), n.whatWasDone),
              (tr('qa.closed_at'), qDate(n.closedAt)),
              (tr('qa.late_reason'), n.lateReason),
            ]),
            if (n.proofPhoto != null) ...[
              QTitle(tr('qa.proof')),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  storageUrl(n.proofPhoto!),
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    color: pal.surface,
                    child: Icon(Icons.broken_image_outlined, color: pal.muted),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ============================================================
// إقفال الإجراء (UC-30): ما تم + صورة إثبات (إجبارية) + سبب التأخير لو متأخرة
// ============================================================

class _CloseSheet extends StatefulWidget {
  final Ncr ncr;

  const _CloseSheet({required this.ncr});

  @override
  State<_CloseSheet> createState() => _CloseSheetState();
}

class _CloseSheetState extends State<_CloseSheet> {
  final _done = TextEditingController();
  final _late = TextEditingController();
  String? _photo;
  bool _tried = false;
  bool _sending = false;

  Ncr get n => widget.ncr;

  @override
  void dispose() {
    _done.dispose();
    _late.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final x = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 80,
    );
    if (x != null) setState(() => _photo = x.path);
  }

  bool get _valid =>
      _done.text.trim().isNotEmpty && _photo != null && (!n.isLate || _late.text.trim().isNotEmpty);

  Future<void> _send() async {
    setState(() => _tried = true);
    if (!_valid) return; // FR-110: لا إقفال دون صورة
    setState(() => _sending = true);
    try {
      final closed = await Quality.close(
        id: n.id,
        whatWasDone: _done.text,
        photoPath: _photo!,
        lateReason: n.isLate ? _late.text : null,
      );
      if (mounted) Navigator.pop(context, closed);
    } catch (e) {
      if (!mounted) return;
      qSnack(
        context,
        Api.isNetworkError(e) ? tr('qa.need_net') : (Api.serverMessage(e) ?? tr('login.error_generic')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final doneEmpty = _tried && _done.text.trim().isEmpty;
    final lateEmpty = _tried && n.isLate && _late.text.trim().isEmpty;

    return Padding(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + inset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('qa.close_action'),
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.text, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${n.referenceNo} — ${n.title}',
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),

            FieldLabel(tr('qa.what_done'), required: true),
            TextField(
              controller: _done,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: pal.text),
              decoration: fieldDecoration(pal, error: doneEmpty ? tr('common.required') : null)
                  .copyWith(hintText: tr('qa.what_done_hint'), hintStyle: TextStyle(color: pal.muted, fontSize: 13.5)),
            ),
            const SizedBox(height: 14),

            FieldLabel(tr('qa.proof'), required: true),
            if (_photo != null)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(File(_photo!), height: 170, width: double.infinity, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: GestureDetector(
                      onTap: () => setState(() => _photo = null),
                      child: const CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.black54,
                        child: Icon(Icons.close_rounded, size: 17, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(tr('act.camera')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: pal.gold,
                        side: BorderSide(color: _tried ? kErrLine : pal.border),
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(tr('act.gallery')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: pal.gold,
                        side: BorderSide(color: _tried ? kErrLine : pal.border),
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ),
                ],
              ),
            if (_tried && _photo == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('qa.proof_required'), style: const TextStyle(color: kErrLine, fontSize: 12.5)),
              ),

            // سبب التأخير (UC-30 مسار 2أ)
            if (n.isLate) ...[
              const SizedBox(height: 14),
              FieldLabel(tr('qa.late_reason'), required: true),
              TextField(
                controller: _late,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: pal.text),
                decoration: fieldDecoration(pal, error: lateEmpty ? tr('common.required') : null),
              ),
            ],

            const SizedBox(height: 18),
            GoldButton(label: tr('qa.close_confirm'), busy: _sending, onPressed: _send),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: pal.muted),
              child: Text(tr('common.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}