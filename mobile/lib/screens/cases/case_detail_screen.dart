import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/appearance.dart';
import '../../core/case_detail.dart';
import '../../core/my_cases.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/risk_matrix.dart';
import '../report/type_sheet.dart';
import '../threads/thread_views.dart';
import '../report/case_draft.dart';
import '../report/new_case_screen.dart';
import '../review/review_bar.dart';

/// تفاصيل بلاغ أرسله الأخصائي (FR-25، FR-26):
/// الرأس (الرقم المرجعي + المرحلة) وثلاثة تبويبات: البلاغ | المسار | المحادثة
class CaseDetailScreen extends StatefulWidget {
  final int id;
  final String referenceNo; // يظهر في الرأس قبل اكتمال التحميل
  final bool archived; // فُتح من الأرشيف

  const CaseDetailScreen({
    super.key,
    required this.id,
    required this.referenceNo,
    this.archived = false,
  });
  @override
  State<CaseDetailScreen> createState() => _CaseDetailScreenState();
}

class _CaseDetailScreenState extends State<CaseDetailScreen> {
  CaseDetail? _c;
  String? _error;
  bool _loading = true;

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
      final c = await CaseDetail.load(widget.id, archived: widget.archived);
      if (mounted) setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = Api.serverMessage(e) ?? tr('thread.load_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final c = _c;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: pal.bg,
        // منسق HSEQ – الحقل: إرسال للإدارة أو إرجاع، والبلاغ في مرحلته (UC-09، UC-12)
        bottomNavigationBar: c != null &&
                !widget.archived &&
                !(Auth.instance.user?.isSpecialist ?? true) &&
                c.stage == 'SiteReview'
            ? ReviewBar(type: 'case', id: widget.id, referenceNo: c.referenceNo)
            : null,
        body: SafeArea(
          child: Column(
            children: [
              // ---------- الرأس ----------
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.arrow_back_rounded,
                          color: pal.text, size: 24),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            c?.referenceNo ?? widget.referenceNo,
                            style: TextStyle(
                              color: pal.text,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          if (c != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${tr('type.${c.type}')} · ${tr('stage.${c.stage}')}',
                              style: TextStyle(
                                color: pal.gold,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              TabBar(
                labelColor: pal.gold,
                unselectedLabelColor: pal.muted,
                indicatorColor: pal.gold,
                indicatorWeight: 2.5,
                dividerColor: pal.border,
                labelStyle:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                unselectedLabelStyle:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                tabs: [
                  Tab(text: tr('case.tab_case')),
                  Tab(text: tr('weekly.tab_path')),
                  Tab(text: tr('weekly.tab_chat')),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _body(pal),
                    PathView(type: 'case', id: widget.id),
                    ChatView(type: 'case', id: widget.id),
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
    if (_loading && _c == null) {
      return Center(child: CircularProgressIndicator(color: pal.gold));
    }
    if (_error != null && _c == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 30),
          ErrorBox(_error!),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(tr('common.retry')),
              style: TextButton.styleFrom(foregroundColor: pal.gold),
            ),
          ),
        ],
      );
    }
    final c = _c!;
    final inc = c.incident;
    final rc = riskColor(c.riskLevel ?? 'Low');

    return RefreshIndicator(
      color: pal.gold,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // ---------- مُرجع ----------
          if (c.isReturned)
            _Banner(
              color: const Color(0xFFE8893A),
              icon: Icons.undo_rounded,
              title: tr('case.returned_title'),
              text: c.returnReason!,
            ),
          // تعديل المُرجَع وإعادة إرساله: للأخصائي فقط
          if (c.isReturned && (Auth.instance.user?.isSpecialist ?? true)) ...[
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () async {
                  // يفتح النموذج معبّى ببيانات البلاغ، النوع والرقم ثابتين
                  final draft = CaseDraft.fromServer(c.raw);
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NewCaseScreen(
                        type: draft.type,
                        draft: draft,
                        error: c.returnReason, // السبب يظهر فوق النموذج
                      ),
                    ),
                  );
                  if (mounted) _load(); // يحدّث التفاصيل بعد الرجوع
                },
                icon: const Icon(Icons.edit_rounded, size: 19),
                label: Text(
                  tr('ret.edit'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBronze,
                  foregroundColor: kBronzeInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // ---------- النوع + الخطورة ----------
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: pal.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
                  ),
                  child: Icon(caseTypeIcon(c.type), color: pal.gold, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('type.${c.type}'),
                        style: TextStyle(
                          color: pal.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (c.text('title') != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          c.text('title')!,
                          style: TextStyle(color: pal.muted, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
                if (c.riskScore != null)
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: rc.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${c.riskScore} · ${tr('risk.${c.riskLevel}')}',
                      style: TextStyle(
                        color: rc,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ---------- الحدث ----------
          _Section(title: tr('report.sec_event'), rows: [
            _row('report.domain',
                c.text('domain') == null ? null : tr('pillar.${c.text('domain')!.toLowerCase()}')),
            _row('report.date', c.text('event_date') == null ? null : _dmy(c.text('event_date')!)),
            _row('report.time', c.text('event_time')),
            _row('report.event_site', c.text('event_site')),
            _row('report.location', c.text('location')),
            _row('report.equipment', c.text('equipment')),
            _row('report.contractor', c.text('contractor_name')),
            _row('report.activity', c.text('activity')),
            _row('report.event_dept', c.text('event_department')),
          ]),

          // ---------- التفاصيل ----------
          _Section(title: tr('report.sec_details'), rows: [
            _row('report.title', c.text('title')),
            _row('report.description', c.text('description')),
            _row('report.potential', c.text('potential_outcome')),
            _row('report.immediate', c.text('immediate_action')),
          ]),

          // ---------- تفاصيل الحادث (FR-17) ----------
          if (inc != null)
            _Section(title: tr('inc.sec_title'), rows: [
              _row('inc.type', _str(inc['incident_type'])),
              _row('inc.qty_bbl', _num(inc['estimated_qty_bbl'], tr('inc.u_bbl'))),
              _row('inc.spilled', _str(inc['spilled_material'])),
              _row('inc.gas_qty', _num(inc['gas_qty_mmscf'], tr('inc.u_mmscf'))),
              _row('inc.harm_q',
                  inc['harm_type'] == null ? null : tr('inc.harm.${inc['harm_type']}')),
              _row('inc.injured_cat', _str(inc['injured_category'])),
              _row(inc['harm_type'] == 'OccupationalIllness' ? 'inc.illness_class' : 'inc.grade',
                  _str(inc['grade_or_class'])),
              _row(inc['harm_type'] == 'OccupationalIllness' ? 'inc.illness_kind' : 'inc.injury_kind',
                  _str(inc['injury_kind'])),
              _row('inc.lost_days', _num(inc['lost_days'], tr('inc.u_days'))),
              _row('inc.shutdown_q',
                  inc['caused_shutdown'] == true ? tr('common.yes') : tr('inc.no')),
              _row('inc.shutdown_type', _str(inc['shutdown_type'])),
              _row('inc.shutdown_hours', _num(inc['shutdown_hours'], tr('inc.u_hours'))),
              _row('inc.function', _str(inc['function'])),
              _row('inc.immediate_cause', _str(inc['immediate_cause'])),
              _row('inc.cause_expl', _str(inc['cause_explanation'])),
            ]),

          // ---------- التصنيف ----------
          _Section(title: tr('report.sec_classify'), rows: [
            _row('report.golden_rule', c.text('golden_rule') ?? tr('report.golden_none')),
            _row('report.department', c.text('concerned_department')),
          ]),

          // ---------- الخطورة ----------
          if (c.likelihood != null && c.severity != null)
            _Section(title: tr('report.sec_risk'), rows: [
              _row('report.likelihood', '${c.likelihood} · ${tr('lik.${c.likelihood}')}'),
              _row('report.severity', '${c.severity} · ${tr('sev.${c.severity}')}'),
              _row('report.risk_level', '${c.riskScore} · ${tr('risk.${c.riskLevel}')}'),
            ]),

          // ---------- الإجراءات ----------
          _Title(tr('report.sec_actions')),
          if (c.actions.isEmpty)
            _Card(
              child: Text(tr('case.no_actions'),
                  style: TextStyle(color: pal.muted, fontSize: 13.5)),
            )
          else
            for (final a in c.actions) ...[
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a['description']?.toString() ?? '',
                      style: TextStyle(color: pal.text, fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${tr('action.${a['type']}')} · ${a['department'] ?? ''} · '
                          '${tr('report.action_due')}: ${_dmy(a['due_date']?.toString() ?? '')}',
                      style: TextStyle(color: pal.gold, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],

          // ---------- الموقع ----------
          if (c.latitude != null && c.longitude != null)
            _Section(title: tr('report.sec_location'), rows: [
              _row('case.coords',
                  '${c.latitude!.toStringAsFixed(6)}, ${c.longitude!.toStringAsFixed(6)}'),
            ]),

          // ---------- الصور ----------
          if (c.photos.isNotEmpty) ...[
            _Title(tr('report.sec_photos')),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final p in c.photos)
                  GestureDetector(
                    onTap: () => _showPhoto(storageUrl(p)),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        storageUrl(p),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: pal.surface,
                          child: Icon(Icons.broken_image_outlined, color: pal.muted),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],

          // ---------- سجل التعديلات (FR-28) ----------
          if ((c.raw['edits'] as List? ?? const []).isNotEmpty)
            _EditLog(edits: List<Map>.from(c.raw['edits'] as List)),
        ],
      ),
    );
  }

  /// صورة بحجم كامل، تُكبَّر بالأصابع
  void _showPhoto(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
            PositionedDirectional(
              top: 4,
              end: 4,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// قطع صغيرة
// ============================================================

/// «2026-12-20» ← «20/12/2026»
String _dmy(String ymd) {
  final p = ymd.split('T').first.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : ymd;
}

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

String? _num(dynamic v, String unit) {
  if (v == null) return null;
  final n = v is num ? v : num.tryParse(v.toString());
  if (n == null) return null;
  final t = n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  return '$t $unit';
}

/// سطر «الاسم: القيمة»، ولا يظهر إذا كانت القيمة فارغة
({String label, String value})? _row(String key, String? value) =>
    value == null ? null : (label: tr(key), value: value);

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, top: 18, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: pal.text,
          fontSize: 15.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: child,
    );
  }
}

/// قسم: عنوان + أسطر «الاسم: القيمة» (يُخفى القسم إن لم يبق فيه سطر)
class _Section extends StatelessWidget {
  final String title;
  final List<({String label, String value})?> rows;

  const _Section({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final shown = rows.whereType<({String label, String value})>().toList();
    if (shown.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(title),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Divider(height: 1, color: pal.border),
                  ),
                Text(
                  shown[i].label,
                  style: TextStyle(
                    color: pal.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  shown[i].value,
                  style: TextStyle(color: pal.text, fontSize: 14, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String text;

  const _Banner({
    required this.color,
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: TextStyle(color: pal.text, fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// سجل تعديلات البلاغ: البيان، والقيمة السابقة والجديدة، ومن عدّل، ومتى (FR-28)
class _EditLog extends StatelessWidget {
  final List<Map> edits;

  const _EditLog({required this.edits});

  static String _v(Object? v) {
    final t = v?.toString().trim() ?? '';
    return t.isEmpty ? '—' : t;
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(tr('elog.title')),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < edits.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Divider(height: 1, color: pal.border),
                  ),
                Text(
                  tr('elog.f.${edits[i]['field']}'),
                  style: TextStyle(
                      color: pal.text, fontSize: 13, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                // تفاصيل الحادث: نص طويل، يكفي أنها عُدّلت
                if (edits[i]['field'] == 'incident')
                  Text(tr('elog.incident_changed'),
                      style: TextStyle(color: pal.text, fontSize: 13))
                else ...[
                  Text('${tr('elog.old')}: ${_v(edits[i]['old_value'])}',
                      style: TextStyle(
                          color: pal.muted,
                          fontSize: 12.5,
                          decoration: TextDecoration.lineThrough)),
                  Text('${tr('elog.new')}: ${_v(edits[i]['new_value'])}',
                      style: TextStyle(color: pal.text, fontSize: 13)),
                ],
                const SizedBox(height: 4),
                Text(
                  '${_v(edits[i]['user'])} · ${tr('roles.${edits[i]['role']}')} · '
                  '${_v(edits[i]['edited_at']).replaceFirst(RegExp(r':\d{2}$'), '')}',
                  style: TextStyle(color: pal.gold, fontSize: 11.5),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}