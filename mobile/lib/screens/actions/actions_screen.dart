import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/field_actions.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../cases/case_detail_screen.dart';

/// إجراءات الحقل (UC-49): الوصف والمسؤول والموعد والحالة، وعلامة «متأخر»
class ActionsScreen extends StatefulWidget {
  /// يفتح على فلتر معيّن، مثل 'late' من رئيسية المنسق
  final String? initialFilter;

  const ActionsScreen({super.key, this.initialFilter});

  @override
  State<ActionsScreen> createState() => _ActionsScreenState();
}

class _ActionsScreenState extends State<ActionsScreen> {
  List<FieldAction> _items = [];
  Map<String, int> _counts = {};
  int _late = 0;
  bool _loading = true;
  Object? _error;

  /// null = الكل، 'late' = المتأخر، أو حالة الإجراء
  String? _filter;

  static const _statuses = [
    'NotSubmitted',
    'ReturnedToSpecialist',
    'AwaitingManagerClose',
    'Closed',
  ];

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (items, counts, late) = await FieldActions.list(
        status: _filter == null || _filter == 'late' ? null : _filter,
        late: _filter == 'late',
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _counts = counts;
        _late = late;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm(FieldAction a) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Pal.of(context).dark ? const Color(0xFF17181C) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _ConfirmSheet(action: a),
    );
    if (ok == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('act.confirmed'))));
      _load();
    }
  }

  int _total() => _counts.values.fold(0, (s, v) => s + v);

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    final chips = <(String?, String, int)>[
      (null, tr('notif.all'), _total()),
      ('late', tr('act.late'), _late),
      for (final s in _statuses) (s, tr('act.st.$s'), _counts[s] ?? 0),
    ];

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            // الرأس
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: pal.text, size: 24),
                  ),
                  Text(
                    tr('act.title'),
                    style: TextStyle(
                        color: pal.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),

            // الفلاتر
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final (key, label, n) in chips) ...[
                    ChoiceChip(
                      label: Text('$label ($n)'),
                      selected: _filter == key,
                      onSelected: (_) {
                        setState(() => _filter = key);
                        _load();
                      },
                      selectedColor: kBronze.withValues(alpha: 0.25),
                      labelStyle: TextStyle(
                        color: key == 'late' && n > 0 ? kErrLine : pal.text,
                      ),
                      side: BorderSide(color: pal.border),
                      backgroundColor: pal.surface,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                color: pal.gold,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    if (_loading)
                      Padding(
                        padding: const EdgeInsets.only(top: 60),
                        child: Center(
                            child: CircularProgressIndicator(color: pal.gold)),
                      )
                    else if (_error != null)
                      _ActEmpty(text: tr('act.load_failed'))
                    else if (_items.isEmpty)
                        _ActEmpty(text: tr('act.empty'))
                      else
                        for (final a in _items) ...[
                          _ActionTile(
                            a: a,
                            onOpen: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CaseDetailScreen(
                                  id: a.caseId,
                                  referenceNo: a.referenceNo,
                                ),
                              ),
                            ),
                            onConfirm: () => _confirm(a),
                          ),
                          const SizedBox(height: 10),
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

/// لون كل حالة
Color _statusColor(String s) => switch (s) {
  'ReturnedToSpecialist' => const Color(0xFFE8893A),
  'AwaitingManagerClose' => const Color(0xFF3A8EE8),
  'Closed' => const Color(0xFF34C17B),
  _ => kBronze,
};

class _ActionTile extends StatelessWidget {
  final FieldAction a;
  final VoidCallback onOpen;
  final VoidCallback onConfirm;

  const _ActionTile({
    required this.a,
    required this.onOpen,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final sc = _statusColor(a.status);

    Widget pill(String text, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              color: c, fontSize: 11.5, fontWeight: FontWeight.w800)),
    );

    Widget info(IconData icon, String text, {Color? color}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color ?? pal.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: color ?? pal.muted, fontSize: 12.5)),
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen, // يفتح البلاغ المرتبط (UC-49 مسار 3أ)
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: pal.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: a.isLate ? kErrLine.withValues(alpha: 0.6) : pal.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // البلاغ + الحالة + متأخر
            Row(
              children: [
                Expanded(
                  child: Text(
                    a.referenceNo,
                    style: TextStyle(
                        color: pal.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800),
                  ),
                ),
                if (a.isLate) ...[
                  pill(tr('act.late'), kErrLine),
                  const SizedBox(width: 6),
                ],
                pill(tr('act.st.${a.status}'), sc),
              ],
            ),
            const SizedBox(height: 6),

            // الوصف
            Text(a.description,
                style: TextStyle(color: pal.text, fontSize: 14)),

            info(Icons.category_outlined, tr('act.type.${a.type}')),
            info(Icons.apartment_outlined,
                '${tr('act.responsible')}: ${a.department}'),
            info(Icons.event_outlined, '${tr('act.due')}: ${a.dueDate}',
                color: a.isLate ? kErrLine : null),

            // سبب إرجاع المدير
            if (a.status == 'ReturnedToSpecialist' && a.returnReason != null)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8893A).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${tr('act.return_reason')}: ${a.returnReason}',
                  style: const TextStyle(
                      color: Color(0xFFE8893A), fontSize: 12.5),
                ),
              ),

            // زر تأكيد التنفيذ (UC-14)
            if (a.canConfirm) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.task_alt_rounded, size: 19),
                  label: Text(tr('act.confirm'),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBronze,
                    foregroundColor: kBronzeInk,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================
// نافذة تأكيد التنفيذ (UC-14): رسالة + صورة إثبات + سبب التأخير
// ============================================================

class _ConfirmSheet extends StatefulWidget {
  final FieldAction action;

  const _ConfirmSheet({required this.action});

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  final _message = TextEditingController();
  final _lateReason = TextEditingController();
  String? _photo;
  bool _sending = false;
  bool _tried = false; // حاول يرسل: نوري الأخطاء

  FieldAction get a => widget.action;

  @override
  void dispose() {
    _message.dispose();
    _lateReason.dispose();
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
      _message.text.trim().isNotEmpty &&
          _photo != null &&
          (!a.isLate || _lateReason.text.trim().isNotEmpty);

  Future<void> _send() async {
    setState(() => _tried = true);
    if (!_valid) return; // FR-41: لا تأكيد دون صورة
    setState(() => _sending = true);
    try {
      await FieldActions.confirm(
        id: a.id,
        message: _message.text.trim(),
        photoPath: _photo!,
        lateReason: a.isLate ? _lateReason.text : null,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(Api.isNetworkError(e)
              ? tr('act.need_net')
              : (Api.serverMessage(e) ?? tr('login.error_generic'))),
        ));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    InputDecoration deco(String hint, bool error) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: pal.muted, fontSize: 13.5),
      filled: true,
      fillColor: pal.surface,
      errorText: error ? tr('act.required') : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: pal.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: pal.border),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('act.confirm'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: pal.text, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${a.referenceNo} — ${a.description}',
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),

            // الرسالة للمدير
            Text(tr('act.message'),
                style: TextStyle(
                    color: pal.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _message,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: pal.text),
              decoration: deco(tr('act.message_hint'),
                  _tried && _message.text.trim().isEmpty),
            ),
            const SizedBox(height: 14),

            // صورة الإثبات (إجبارية)
            Text(tr('act.photo'),
                style: TextStyle(
                    color: pal.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (_photo != null)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(File(_photo!),
                        height: 170,
                        width: double.infinity,
                        fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: GestureDetector(
                      onTap: () => setState(() => _photo = null),
                      child: const CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.black54,
                        child: Icon(Icons.close_rounded,
                            size: 17, color: Colors.white),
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
                        side: BorderSide(
                            color: _tried ? kErrLine : pal.border),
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
                        side: BorderSide(
                            color: _tried ? kErrLine : pal.border),
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ),
                ],
              ),
            if (_tried && _photo == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('act.photo_required'),
                    style: const TextStyle(color: kErrLine, fontSize: 12.5)),
              ),

            // سبب التأخير (FR-133)
            if (a.isLate) ...[
              const SizedBox(height: 14),
              Text(tr('act.late_reason'),
                  style: const TextStyle(
                      color: kErrLine, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextField(
                controller: _lateReason,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: pal.text),
                decoration: deco(tr('act.late_reason_hint'),
                    _tried && _lateReason.text.trim().isEmpty),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _sending ? null : _send,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBronze,
                  foregroundColor: kBronzeInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: _sending
                    ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4))
                    : Text(tr('act.send'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
            TextButton(
              onPressed: _sending ? null : () => Navigator.pop(context, false),
              style: TextButton.styleFrom(foregroundColor: pal.muted),
              child: Text(tr('common.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActEmpty extends StatelessWidget {
  final String text;

  const _ActEmpty({required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(Icons.assignment_turned_in_outlined,
              color: pal.muted, size: 44),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 14)),
        ],
      ),
    );
  }
}