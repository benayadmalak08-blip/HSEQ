import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api.dart';
import '../../core/appearance.dart';
import '../../core/threads.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/form_parts.dart';

/// تبويبا «المسار» و«المحادثة»: يخدمان البلاغ (case) والتقرير الأسبوعي (weekly_report)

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
              // عند من العنصر الآن
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kBronze.withValues(alpha: pal.dark ? 0.08 : 0.10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: pal.goldBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      d.holderRole == null
                          ? Icons.task_alt_rounded
                          : Icons.person_pin_circle_outlined,
                      color: pal.gold,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('stage.${d.stage}'),
                            style: TextStyle(
                              color: pal.text,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.holderRole == null
                                ? tr('thread.closed')
                                : '${tr('thread.now_at')}: ${_role(d.holderRole)}',
                            style: TextStyle(color: pal.muted, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (d.items.isEmpty)
                Text(
                  tr('thread.path_empty'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.muted, fontSize: 13.5),
                )
              else
                for (var i = 0; i < d.items.length; i++)
                  _StepRow(step: d.items[i], last: i == d.items.length - 1),
            ],
        ],
      ),
    );
  }
}

/// مرحلة واحدة في الخط الزمني
class _StepRow extends StatelessWidget {
  final PathStep step;
  final bool last;

  const _StepRow({required this.step, required this.last});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final who = step.user == null
        ? tr('thread.by_system')
        : '${step.user!.name} · ${_role(step.user!.role)}';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // النقطة والخط
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: last ? pal.gold : pal.bg,
                    border: Border.all(color: pal.gold, width: 2),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(width: 2, color: pal.goldBorder),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('stage.${step.toStage}'),
                    style: TextStyle(
                      color: pal.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(who, style: TextStyle(color: pal.gold, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  Text(_when(step.at),
                      style: TextStyle(color: pal.muted, fontSize: 12)),
                  if ((step.note ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: pal.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: pal.border),
                      ),
                      child: Text(
                        '${tr('thread.note')}: ${step.note!.trim()}',
                        style: TextStyle(
                            color: pal.text, fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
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
                  for (final m in d.messages) _Bubble(message: m),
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

/// فقاعة رسالة: رسائلي في نهاية السطر (مثل تطبيقات المحادثة)، وغيري في بدايته، والنظام في الوسط
class _Bubble extends StatelessWidget {
  final ChatMessage message;

  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final m = message;

    if (m.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: pal.border),
            ),
            child: Text(
              '${tr('chat.system')}: ${m.text}',
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.muted, fontSize: 12),
            ),
          ),
        ),
      );
    }

    final who = m.user == null ? '' : '${m.user!.name} · ${_role(m.user!.role)}';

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
              if (!m.mine && who.isNotEmpty) ...[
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
              // الوقت + المرحلة وقت الرسالة (FR-78)
              Text(
                '${_when(m.sentAt)} · ${tr('stage.${m.stageAtTime}')}',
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