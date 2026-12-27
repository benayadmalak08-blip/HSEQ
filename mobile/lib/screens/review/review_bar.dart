import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/review.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';

/// شريط قرار منسق HSEQ – الحقل أسفل البلاغ أو التقرير:
/// «إرجاع» (UC-12) و«إرسال للإدارة» (UC-09). يظهر فقط والعنصر في مرحلته.
class ReviewBar extends StatefulWidget {
  final String type; // case / weekly_report / monthly_report
  final int id;
  final String referenceNo;

  const ReviewBar({
    super.key,
    required this.type,
    required this.id,
    required this.referenceNo,
  });

  @override
  State<ReviewBar> createState() => _ReviewBarState();
}

class _ReviewBarState extends State<ReviewBar> {
  bool _busy = false;

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// بعد النجاح: تحديث «بانتظار مراجعتي» والرجوع للقائمة
  void _done(String text) {
    ReviewInbox.instance.refresh();
    _snack(text);
    Navigator.of(context).pop(true);
  }

  void _fail(Object e) {
    _snack(Api.isNetworkError(e)
        ? tr('rev.need_net')
        : (Api.serverMessage(e) ?? tr('login.error_generic')));
  }

  // ---------- UC-09: الإرسال إلى الإدارة ----------
  Future<void> _forward() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('rev.forward')),
        content: Text(tr('rev.forward_confirm')
            .replaceAll('{ref}', widget.referenceNo)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('common.cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('rev.forward'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      try {
        await ReviewActions.forward(widget.type, widget.id);
      } on LateReasonNeeded {
        // التقرير متأخر عن موعده: سبب التأخير ثم الإرسال (مسار 3أ)
        if (!mounted) return;
        final reason = await askReviewText(
          context,
          title: tr('rev.late_title'),
          note: tr('rev.late_note'),
          hint: tr('rev.late_hint'),
          action: tr('rev.forward'),
        );
        if (reason == null) return;
        await ReviewActions.forward(widget.type, widget.id, lateReason: reason);
      }
      if (mounted) _done(tr('rev.forwarded'));
    } catch (e) {
      if (mounted) _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- UC-12: الإرجاع للأخصائي بسبب مكتوب ----------
  Future<void> _return() async {
    final reason = await askReviewText(
      context,
      title: tr('rev.return'),
      note: tr('rev.return_note'),
      hint: tr('rev.return_hint'),
      action: tr('rev.return'),
    );
    if (reason == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ReviewActions.sendBack(widget.type, widget.id, reason);
      if (mounted) _done(tr('rev.returned'));
    } catch (e) {
      if (mounted) _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border(top: BorderSide(color: pal.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _return,
                icon: const Icon(Icons.undo_rounded, size: 19),
                label: Text(tr('rev.return'),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE8893A),
                  side: const BorderSide(color: Color(0xFFE8893A)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _forward,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2))
                    : const Icon(Icons.send_rounded, size: 19),
                label: Text(tr('rev.forward'),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBronze,
                  foregroundColor: kBronzeInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// نافذة نص إلزامي (سبب الإرجاع أو سبب التأخير). null = ألغى (UC-12 مسار 3ب)
Future<String?> askReviewText(
  BuildContext context, {
  required String title,
  required String note,
  required String hint,
  required String action,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor:
        Pal.of(context).dark ? const Color(0xFF17181C) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _TextSheet(title: title, note: note, hint: hint, action: action),
  );
}

class _TextSheet extends StatefulWidget {
  final String title;
  final String note;
  final String hint;
  final String action;

  const _TextSheet({
    required this.title,
    required this.note,
    required this.hint,
    required this.action,
  });

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  final _c = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _tried = true);
    final t = _c.text.trim();
    if (t.isEmpty) return; // السبب إلزامي (UC-12 مسار 3أ)
    Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final empty = _tried && _c.text.trim().isEmpty;

    return Padding(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: pal.text, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(widget.note,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 13)),
          const SizedBox(height: 14),
          TextField(
            controller: _c,
            autofocus: true,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: pal.text),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: TextStyle(color: pal.muted, fontSize: 13.5),
              filled: true,
              fillColor: pal.surface,
              errorText: empty ? tr('rev.reason_required') : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: pal.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: pal.border),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: kBronze,
                foregroundColor: kBronzeInk,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(widget.action,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: pal.muted),
            child: Text(tr('common.cancel')),
          ),
        ],
      ),
    );
  }
}