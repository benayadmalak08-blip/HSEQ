import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/threads.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';

/// تبويبا «المسار» و«المحادثة»: يخدمان البلاغ والتقارير الأسبوعية والشهرية والجودة

String _when(DateTime d) => DateFormat('dd/MM/yyyy  HH:mm').format(d);

String _role(String? r) => r == null || r.isEmpty ? '' : tr('roles.$r');

// ============================================================
// المسار: من عنده العنصر الآن، ثم المراحل بالترتيب (خط زمني)
// ============================================================

class PathView extends StatefulWidget {
  final String type;
  final int id;

  const PathView({super.key, required this.type, required this.id});

  @override
  State<PathView> createState() => _PathViewState();
}

class _PathViewState extends State<PathView>
    with AutomaticKeepAliveClientMixin {
  PathData? _data;
  String? _error;
  bool _loading = true;

  @override
  bool get wantKeepAlive => true; // لا يُعاد التحميل كلما تنقلت بين التبويبات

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
      final d = await Threads.path(widget.type, widget.id);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = Api.serverMessage(e) ?? tr('thread.load_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final pal = Pal.of(context);
    final d = _data;

    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (_loading && d == null)
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Center(child: CircularProgressIndicator(color: pal.gold)),
            )
          else if (_error != null && d == null)
            _Retry(message: _error!, onRetry: _load)
          else if (d != null) ...[
              // عند من العنصر الآن، ومن وقتاش
              _HolderCard(data: d),
              const SizedBox(height: 18),
              if (d.items.isEmpty)
                Text(
                  tr('thread.path_empty'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.muted, fontSize: 13.5),
                )
              else
                // الأحدث فوق
                for (final (i, e) in _events(d.items, widget.type).reversed.indexed)
                  _StepRow(event: e, last: i == d.items.length - 1),
            ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// المسار: كل انتقال يُعرض كـ«حدث» (شن صار)، مش اسم المرحلة اللي وصلها
// ------------------------------------------------------------

/// ترتيب المراحل: الانتقال لمرحلة أقدم = إرجاع، ولأحدث = إحالة
const _order = [
  'Draft',
  'SiteReview',
  'HQReview',
  'HQConfirm',
  'MonitorApproval',
  'ManagerApproval',
  'InExecution',
  'Closed',
];

/// صاحب كل مرحلة (نفس جدول الخادم)
const _holder = {
  'Draft': 'SiteReportsSpecialist',
  'SiteReview': 'SiteHSEQCoordinator',
  'HQReview': 'HQReportsSpecialist',
  'HQConfirm': 'HQCoordinator',
  'MonitorApproval': 'Monitor',
  'ManagerApproval': 'DepartmentManager',
  'InExecution': 'HQCoordinator',
};

/// مسار الجودة (التدقيق وحالة عدم المطابقة)
const _qOrder = [
  'SiteCoordinator',
  'QualityReview',
  'ManagerApproval',
  'InExecution',
  'Closed',
];

const _qHolder = {
  'SiteCoordinator': 'SiteHSEQCoordinator',
  'QualityReview': 'QualityCoordinator',
  'ManagerApproval': 'DepartmentManager',
  'InExecution': 'SiteHSEQCoordinator',
};

bool _isQuality(String type) => type == 'audit' || type == 'nonconformity';

enum _Kind { submitted, resubmitted, returned, forwarded, approved, closed, update }

class _Event {
  final _Kind kind;
  final String title;
  final PathStep step;

  const _Event(this.kind, this.title, this.step);
}

List<_Event> _events(List<PathStep> steps, String type) {
  final out = <_Event>[];
  var returnedBefore = false;
  final quality = _isQuality(type);
  final order = quality ? _qOrder : _order;
  final holder = quality ? _qHolder : _holder;
  // أول وصول للمراجِع: SiteReview للبلاغ والتقارير، QualityReview للجودة
  final firstStage = quality ? 'QualityReview' : 'SiteReview';
  final submittedKey = switch (type) {
    'case' => 'path.submitted_case',
    'audit' => 'path.submitted_audit',
    'nonconformity' => 'path.submitted_ncr',
    _ => 'path.submitted_report',
  };

  for (final s in steps) {
    final from = s.fromStage == null ? -1 : order.indexOf(s.fromStage!);
    final to = order.indexOf(s.toStage);
    final toRole = holder[s.toStage];
    final roleName = toRole == null ? '' : tr('roles.$toRole');

    _Event e;
    if (s.fromStage == s.toStage) {
      // نفس المرحلة: تحديث، مثل تأكيد تنفيذ إجراء
      e = _Event(_Kind.update, tr('path.update'), s);
    } else if (s.toStage == 'Closed') {
      e = _Event(_Kind.closed, tr('path.closed'), s);
    } else if (s.toStage == 'InExecution' && from < to) {
      e = _Event(_Kind.approved, tr('path.approved'), s);
    } else if (from >= 0 && to < from) {
      returnedBefore = true;
      e = _Event(_Kind.returned, tr('path.returned').replaceAll('{role}', roleName), s);
    } else if (s.toStage == firstStage) {
      e = returnedBefore
          ? _Event(_Kind.resubmitted, tr('path.resubmitted'), s)
          : _Event(_Kind.submitted, tr(submittedKey), s);
    } else {
      e = _Event(_Kind.forwarded, tr('path.forwarded').replaceAll('{role}', roleName), s);
    }
    out.add(e);
  }
  return out;
}

/// «منذ 3 ساعات»
String _since(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) {
    return tr('path.ago_m').replaceAll('{n}', '${d.inMinutes < 1 ? 1 : d.inMinutes}');
  }
  if (d.inHours < 24) return tr('path.ago_h').replaceAll('{n}', '${d.inHours}');
  return tr('path.ago_d').replaceAll('{n}', '${d.inDays}');
}

/// عند من العنصر الآن، ومن وقتاش
class _HolderCard extends StatelessWidget {
  final PathData data;

  const _HolderCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final d = data;
    final closed = d.holderRole == null;
    final since = d.items.isEmpty ? null : _since(d.items.last.at);
    final color = closed ? const Color(0xFF34C17B) : pal.gold;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: pal.dark ? 0.08 : 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(
            closed ? Icons.task_alt_rounded : Icons.person_pin_circle_outlined,
            color: color,
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  closed
                      ? tr('thread.closed')
                      : '${tr('thread.now_at')}: ${_role(d.holderRole)}',
                  style: TextStyle(
                    color: pal.text,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  since == null
                      ? tr('stage.${d.stage}')
                      : '${tr('stage.${d.stage}')} · ${tr('path.since').replaceAll('{t}', since)}',
                  style: TextStyle(color: pal.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// حدث واحد في الخط الزمني: أيقونة ولون حسب نوعه، ومن، ومتى، والسبب
class _StepRow extends StatelessWidget {
  final _Event event;
  final bool last;

  const _StepRow({required this.event, required this.last});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final step = event.step;
    final who = step.user == null
        ? tr('thread.by_system')
        : '${step.user!.name} · ${_role(step.user!.role)}';

    final (IconData icon, Color color) = switch (event.kind) {
      _Kind.submitted => (Icons.note_add_outlined, const Color(0xFF34C17B)),
      _Kind.resubmitted => (Icons.send_rounded, const Color(0xFF4F7BFF)),
      _Kind.returned => (Icons.undo_rounded, const Color(0xFFE8893A)),
      _Kind.forwarded => (Icons.send_rounded, const Color(0xFF4F7BFF)),
      _Kind.approved => (Icons.verified_outlined, const Color(0xFF34C17B)),
      _Kind.closed => (Icons.task_alt_rounded, const Color(0xFF34C17B)),
      _Kind.update => (Icons.edit_note_rounded, pal.gold),
    };
    final note = (step.note ?? '').trim();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الأيقونة والخط
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.15),
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: pal.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20, top: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: TextStyle(
                      color: event.kind == _Kind.returned ? color : pal.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(who, style: TextStyle(color: pal.muted, fontSize: 12.5)),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: event.kind == _Kind.returned
                            ? color.withValues(alpha: 0.08)
                            : pal.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: event.kind == _Kind.returned
                              ? color.withValues(alpha: 0.35)
                              : pal.border,
                        ),
                      ),
                      child: Text(
                        note,
                        style: TextStyle(
                            color: pal.text, fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(_when(step.at),
                      style: TextStyle(color: pal.muted, fontSize: 11.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// المحادثة: الرسائل بترتيبها، وخانة الكتابة لمن يُسمح له (BR-22)
// ============================================================

class ChatView extends StatefulWidget {
  final String type;
  final int id;

  const ChatView({super.key, required this.type, required this.id});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView>
    with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  ChatData? _data;
  String? _error;
  bool _loading = true;
  bool _sending = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await Threads.messages(widget.type, widget.id);
      if (!mounted) return;
      setState(() => _data = d);
      _toBottom();
    } catch (e) {
      if (mounted) setState(() => _error = Api.serverMessage(e) ?? tr('thread.load_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final d = await Threads.send(widget.type, widget.id, text);
      if (!mounted) return;
      _text.clear();
      setState(() => _data = d);
      _toBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(Api.serverMessage(e) ?? tr('chat.send_error')),
          ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final pal = Pal.of(context);
    final d = _data;

    if (_loading && d == null) {
      return Center(child: CircularProgressIndicator(color: pal.gold));
    }
    if (_error != null && d == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [_Retry(message: _error!, onRetry: _load)],
      );
    }
    if (d == null) return const SizedBox.shrink();

    // لم تُفتح بعد (FR-76)
    if (!d.open) {
      return _Info(icon: Icons.forum_outlined, text: tr('chat.not_open'));
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: pal.gold,
            onRefresh: _load,
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              children: [
                if (d.messages.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      tr('chat.empty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: pal.muted, fontSize: 13.5),
                    ),
                  )
                else
                  ..._chatItems(d.messages),
              ],
            ),
          ),
        ),
        // الكتابة، أو سبب القراءة فقط (FR-77، FR-80)
        if (d.writeBlock == null)
          _Composer(controller: _text, sending: _sending, onSend: _send)
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: pal.bg,
              border: Border(top: BorderSide(color: pal.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.visibility_outlined, color: pal.muted, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('chat.${d.writeBlock}'),
                    style: TextStyle(color: pal.muted, fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// عناصر المحادثة بالترتيب: كل ما تتغير المرحلة يطلع فاصل من النظام باسمها (FR-78)،
/// ورسائل النظام نفسها تبين تغيّر المرحلة فما يتكررش الفاصل بعدها
List<Widget> _chatItems(List<ChatMessage> messages) {
  final out = <Widget>[];
  String? stage;
  for (final m in messages) {
    if (m.system) {
      out.add(_SystemNote(text: m.text, at: m.sentAt));
    } else {
      if (m.stageAtTime != stage) {
        out.add(_SystemNote(text: tr('stage.${m.stageAtTime}'), at: null));
      }
      out.add(_Bubble(message: m));
    }
    stage = m.stageAtTime;
  }
  return out;
}

/// رسالة من النظام في نص المحادثة (تغيّر المرحلة، الإرجاع، الإقفال…)
class _SystemNote extends StatelessWidget {
  final String text;
  final DateTime? at;

  const _SystemNote({required this.text, required this.at});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(child: Divider(color: pal.border, height: 1)),
          const SizedBox(width: 8),
          Flexible(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: pal.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: pal.border),
              ),
              child: Text(
                at == null ? text : '$text · ${_when(at!)}',
                textAlign: TextAlign.center,
                style: TextStyle(color: pal.muted, fontSize: 12, height: 1.35),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Divider(color: pal.border, height: 1)),
        ],
      ),
    );
  }
}

/// فقاعة رسالة: رسائلي في نهاية السطر (مثل تطبيقات المحادثة)، وغيري في بدايته
/// فوق: الاسم والدور («أنت» لرسائلي) · تحت: الوقت بس
class _Bubble extends StatelessWidget {
  final ChatMessage message;

  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final m = message;
    final role = _role(m.user?.role);
    final name = m.mine ? tr('chat.you') : (m.user?.name ?? '');
    final who = [name, role].where((x) => x.isNotEmpty).join(' · ');

    return Align(
      alignment: m.mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
          decoration: BoxDecoration(
            color: m.mine
                ? kBronze.withValues(alpha: pal.dark ? 0.18 : 0.16)
                : pal.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: m.mine ? pal.goldBorder : pal.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (who.isNotEmpty) ...[
                Text(
                  who,
                  style: TextStyle(
                    color: pal.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              Text(
                m.text,
                style: TextStyle(color: pal.text, fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 5),
              Text(
                _when(m.sentAt),
                style: TextStyle(color: pal.muted, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// خانة الكتابة وزر الإرسال
class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: pal.bg,
        border: Border(top: BorderSide(color: pal.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  keyboardType: TextInputType.multiline,
                  style: TextStyle(color: pal.text, fontSize: 14),
                  cursorColor: pal.gold,
                  decoration: fieldDecoration(pal).copyWith(
                    hintText: tr('chat.hint'),
                    hintStyle: TextStyle(color: pal.muted),
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 48,
                height: 48,
                child: ElevatedButton(
                  onPressed: sending ? null : onSend,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBronze,
                    foregroundColor: kBronzeInk,
                    disabledBackgroundColor: kBronze.withValues(alpha: 0.4),
                    padding: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: sending
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2, color: kBronzeInk),
                  )
                  // السهم ينقلب وحده في العربي
                      : const Icon(Icons.send_rounded, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr('chat.no_edit'),
            style: TextStyle(color: pal.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Info({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kBronze.withValues(alpha: 0.08),
                border: Border.all(color: pal.goldBorder),
              ),
              child: Icon(icon, color: pal.gold, size: 32),
            ),
            const SizedBox(height: 14),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 13.5, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _Retry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _Retry({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Column(
      children: [
        const SizedBox(height: 30),
        ErrorBox(message),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(tr('common.retry')),
          style: TextButton.styleFrom(foregroundColor: pal.gold),
        ),
      ],
    );
  }
}