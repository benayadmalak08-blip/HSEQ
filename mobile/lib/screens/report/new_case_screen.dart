import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/appearance.dart';
import '../../core/drafts.dart';
import '../../core/lookups.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import 'action_sheet.dart';
import 'case_draft.dart';
import 'form_parts.dart';
import 'incident_section.dart';
import 'location_card.dart';
import 'photos_card.dart';
import 'review_screen.dart';
import 'risk_matrix.dart';
import 'type_sheet.dart';
import '../../core/my_cases.dart';

/// نموذج البلاغ الجديد (UC-06، UC-07).
/// الحقول بنفس أعمدة سجل الشركة وترتيبها.
class NewCaseScreen extends StatefulWidget {
  /// UA أو UC أو NM أو INC
  final String type;

  /// مسودة محفوظة تُفتح لتكملتها (UC-45 مسار 3أ)
  final CaseDraft? draft;

  /// سبب رفض الخادم إن رجع البلاغ مسودة
  final String? error;

  const NewCaseScreen({
    super.key,
    required this.type,
    this.draft,
    this.error,
  });

  @override
  State<NewCaseScreen> createState() => _NewCaseScreenState();
}

class _NewCaseScreenState extends State<NewCaseScreen> {
  late Future<Lookups> _lookups = Lookups.load();
  late final CaseDraft _draft = widget.draft ?? CaseDraft.create(widget.type);
  void _retry() => setState(() => _lookups = Lookups.load(refresh: true));

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            // الرأس: رجوع + «بلاغ جديد» + النوع
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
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
                          widget.draft?.resubmitId != null
                              ? tr('ret.edit_title')
                              : tr('report.new'),
                          style: TextStyle(
                            color: pal.text,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(caseTypeIcon(widget.type),
                                color: pal.gold, size: 15),
                            const SizedBox(width: 5),
                            Text(
                              tr('type.${widget.type}'),
                              style: TextStyle(
                                color: pal.gold,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<Lookups>(
                future: _lookups,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return Center(
                      child: CircularProgressIndicator(color: pal.gold),
                    );
                  }
                  if (snap.hasError) {
                    return _LoadError(onRetry: _retry);
                  }
                  return _CaseForm(
                    draft: _draft,
                    lookups: snap.data!,
                    error: widget.error,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تعذّر تحميل القوائم أول مرة (لا اتصال ولا نسخة محفوظة)
class _LoadError extends StatelessWidget {
  final VoidCallback onRetry;

  const _LoadError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, color: pal.muted, size: 44),
            const SizedBox(height: 12),
            Text(
              tr('report.load_failed'),
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.text, fontSize: 14.5),
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: pal.gold),
              child: Text(
                tr('common.retry'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// النموذج
// ============================================================

class _CaseForm extends StatefulWidget {
  final CaseDraft draft;
  final Lookups lookups;

  /// سبب رفض الخادم إن وُجد (يظهر فوق النموذج)
  final String? error;

  const _CaseForm({required this.draft, required this.lookups, this.error});

  @override
  State<_CaseForm> createState() => _CaseFormState();
}

class _CaseFormState extends State<_CaseForm> {
  final _formKey = GlobalKey<FormState>();

  CaseDraft get d => widget.draft;
  Lookups get l => widget.lookups;

  // الحقول اللي تتعبّى من زر أو اقتراح تحتاج متحكّم
  late final _site = TextEditingController(text: d.eventSite);
  late final _equipment = TextEditingController(text: d.equipment);
  late final _contractor = TextEditingController(text: d.contractorName);

  @override
  void dispose() {
    _site.dispose();
    _equipment.dispose();
    _contractor.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // التاريخ: من سنة فاتت لين اليوم (لا مستقبل، FR-18)
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: d.eventAt,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (picked == null) return;
    _setEventAt(DateTime(picked.year, picked.month, picked.day,
        d.eventAt.hour, d.eventAt.minute));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(d.eventAt),
    );
    if (picked == null) return;
    _setEventAt(DateTime(d.eventAt.year, d.eventAt.month, d.eventAt.day,
        picked.hour, picked.minute));
  }

  void _setEventAt(DateTime v) {
    if (v.isAfter(DateTime.now())) {
      _snack(tr('report.future'));
      return;
    }
    setState(() => d.eventAt = v);
  }

  // إضافة إجراء أو تعديله (UC-46)
  Future<void> _editAction([int? index]) async {
    final result = await showActionSheet(
      context,
      lookups: l,
      initial: index == null ? null : d.actions[index],
    );
    if (result == null) return;
    setState(() {
      if (index == null) {
        d.actions.add(result);
      } else {
        d.actions[index] = result;
      }
    });
  }

  // FR-18: يبيّن النقص، ثم شاشة «مراجعة قبل الإرسال»
  void _review() {
    if (!_formKey.currentState!.validate()) {
      _snack(tr('report.fix_errors'));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(draft: d, lookups: l),
      ),
    );
  }

  // FR-22: يُحفظ بدون تحقق وبدون رقم (UC-45 خطوة 2)
  Future<void> _saveDraft() async {
    await Drafts.instance.save(d, 'draft');
    if (!mounted) return;
    _snack(tr('report.draft_saved'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final isInc = d.type == 'INC';
    final suggestions = l.eventSites.take(6).toList();
    final deptName = PickField(
      label: '',
      items: l.departments,
      value: null,
      onChanged: (_) {},
    ).nameOf;
    // لون الدبوس: لون مستوى الخطورة إذا حُدد
    final score = d.riskScore;
    final pinColor = score == null ? null : riskColor(riskLevel(score));

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              children: [
                if (l.fromCache) const _OfflineBanner(),
                // سبب رفض الخادم (البلاغ رجع مسودة ليُصحَّح)
                if (widget.error != null)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kErrLine.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border:
                      Border.all(color: kErrLine.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      widget.error!,
                      style: const TextStyle(color: kErr, fontSize: 13),
                    ),
                  ),

                // ---------- الحدث ----------
                SectionTitle(tr('report.sec_event')),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FieldLabel(tr('report.domain'), required: true),
                      _DomainPicker(
                        value: d.domain,
                        onChanged: (v) => setState(() => d.domain = v),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TapField(
                              label: tr('report.date'),
                              value:
                              DateFormat('yyyy-MM-dd').format(d.eventAt),
                              icon: Icons.calendar_today_outlined,
                              onTap: _pickDate,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TapField(
                              label: tr('report.time'),
                              value: DateFormat('HH:mm').format(d.eventAt),
                              icon: Icons.schedule_rounded,
                              onTap: _pickTime,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextInput(
                        label: tr('report.event_site'),
                        controller: _site,
                        required: true,
                        validator: requiredText,
                        onChanged: (v) => d.eventSite = v,
                      ),
                      // اقتراحات من البلاغات السابقة للحقل (FR-13)
                      if (suggestions.isNotEmpty)
                        SuggestionChips(
                          items: suggestions,
                          onTap: (s) {
                            _site.text = s;
                            d.eventSite = s;
                          },
                        ),
                      const SizedBox(height: 14),
                      TextInput(
                        label: tr('report.location'),
                        initial: d.location,
                        required: true,
                        maxLines: null,
                        validator: requiredText,
                        onChanged: (v) => d.location = v,
                      ),
                    ],
                  ),
                ),

                // ---------- الموقع على الخريطة (FR-13، UC-06 خطوة 2) ----------
                const SizedBox(height: 14),
                AppCard(
                  child: FormField<bool>(
                    initialValue: d.lat != null,
                    validator: (_) =>
                    d.lat == null ? tr('report.location_required') : null,
                    builder: (state) => LocationCard(
                      lat: d.lat,
                      lng: d.lng,
                      pinColor: pinColor,
                      error: state.errorText,
                      onChanged: (lat, lng) {
                        setState(() {
                          d.lat = lat;
                          d.lng = lng;
                        });
                        state.didChange(true);
                      },
                    ),
                  ),
                ),
                // ---------- تفاصيل الحادث (FR-17، UC-07 خطوة 3–5) ----------
                if (isInc) ...[
                  SectionTitle(tr('inc.sec_title')),
                  IncidentSection(
                    incident: d.incident,
                    lookups: l,
                    onChanged: () => setState(() {}),
                  ),
                ],
                // ---------- التفاصيل ----------
                SectionTitle(tr('report.sec_details')),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextInput(
                        label: tr('report.equipment'),
                        controller: _equipment,
                        required: true,
                        validator: requiredText,
                        onChanged: (v) => d.equipment = v,
                      ),
                      SuggestionChips(
                        items: [tr('report.none')],
                        onTap: (_) {
                          _equipment.text = 'N/A';
                          d.equipment = 'N/A';
                        },
                      ),
                      const SizedBox(height: 14),
                      TextInput(
                        label: tr('report.contractor'),
                        controller: _contractor,
                        required: true,
                        validator: requiredText,
                        onChanged: (v) => d.contractorName = v,
                      ),
                      SuggestionChips(
                        items: [tr('report.none')],
                        onTap: (_) {
                          _contractor.text = 'N/A';
                          d.contractorName = 'N/A';
                        },
                      ),
                      const SizedBox(height: 14),
                      TextInput(
                        label: tr('report.activity'),
                        initial: d.activity,
                        required: true,
                        validator: requiredText,
                        onChanged: (v) => d.activity = v,
                      ),
                      const SizedBox(height: 14),
                      // قسم الحدث: عمود DEPT في سجل الشركة (بعد Activity)
                      PickField(
                        label: tr('report.event_dept'),
                        items: l.departments,
                        value: d.eventDepartmentId,
                        required: true,
                        onChanged: (v) =>
                            setState(() => d.eventDepartmentId = v),
                      ),
                      const SizedBox(height: 14),
                      TextInput(
                        label: tr('report.title'),
                        initial: d.title,
                        required: true,
                        maxLines: null,
                        maxLength: 255,
                        validator: requiredText,
                        onChanged: (v) => d.title = v,
                      ),
                      const SizedBox(height: 6),
                      TextInput(
                        label: tr('report.description'),
                        initial: d.description,
                        maxLines: null,
                        onChanged: (v) => d.description = v,
                      ),
                      // نموذج F-182 للحوادث ما فيهش «النتائج المحتملة»
                      if (!isInc) ...[
                        const SizedBox(height: 14),
                        TextInput(
                          label: tr('report.potential'),
                          initial: d.potentialOutcome,
                          required: true,
                          maxLines: null,
                          validator: requiredText,
                          onChanged: (v) => d.potentialOutcome = v,
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextInput(
                        label: tr('report.immediate'),
                        initial: d.immediateAction,
                        maxLines: null,
                        onChanged: (v) => d.immediateAction = v,
                      ),
                    ],
                  ),
                ),

                // ---------- الصور (FR-14) ----------
                SectionTitle(tr('report.sec_photos')),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // صور البلاغ المُرجَع المحفوظة في الخادم: X يشيلها
                      if (d.keepPhotos.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final p in d.keepPhotos)
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      storageUrl(p.path),
                                      width: 76,
                                      height: 76,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 2,
                                    left: 2,
                                    child: GestureDetector(
                                      onTap: () => setState(
                                              () => d.keepPhotos.remove(p)),
                                      child: const CircleAvatar(
                                        radius: 11,
                                        backgroundColor: Colors.black54,
                                        child: Icon(Icons.close_rounded,
                                            size: 14, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      PhotosCard(
                        limit: PhotosCard.max - d.keepPhotos.length,
                        photos: d.photos,
                        onAdd: (paths) =>
                            setState(() => d.photos.addAll(paths)),
                        onRemove: (i) =>
                            setState(() => d.photos.removeAt(i)),
                      ),
                    ],
                  ),
                ),
                // ---------- التصنيف ----------
                SectionTitle(tr('report.sec_classify')),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // القاعدة الذهبية: اختيارية
                      PickField(
                        label: tr('report.golden_rule'),
                        items: l.goldenRules,
                        value: d.goldenRuleId,
                        noneLabel: tr('report.golden_none'),
                        onChanged: (v) => setState(() => d.goldenRuleId = v),
                      ),
                      const SizedBox(height: 14),
                      // الجهة المعنية: إلزامية
                      PickField(
                        label: tr('report.department'),
                        items: l.departments,
                        value: d.departmentId,
                        required: true,
                        onChanged: (v) => setState(() => d.departmentId = v),
                      ),
                    ],
                  ),
                ),

                // ---------- تقييم الخطورة (FR-15، الملحق أ) ----------
                SectionTitle(tr('report.sec_risk')),
                AppCard(
                  child: FormField<int>(
                    initialValue: d.riskScore,
                    validator: (_) =>
                    d.riskScore == null ? tr('report.risk_required') : null,
                    builder: (state) => RiskMatrix(
                      likelihood: d.likelihood,
                      severity: d.severity,
                      error: state.errorText,
                      onPick: (lik, sev) {
                        setState(() {
                          d.likelihood = lik;
                          d.severity = sev;
                        });
                        state.didChange(lik * sev);
                      },
                    ),
                  ),
                ),

                // ---------- الإجراءات المقترحة (FR-16، UC-46) ----------
                SectionTitle(tr('report.sec_actions')),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr('report.actions_hint'),
                        style: TextStyle(color: pal.muted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < d.actions.length; i++) ...[
                        _ActionTile(
                          action: d.actions[i],
                          departmentName:
                          deptName(d.actions[i].departmentId) ?? '—',
                          onTap: () => _editAction(i),
                          onDelete: () =>
                              setState(() => d.actions.removeAt(i)),
                        ),
                        const SizedBox(height: 8),
                      ],
                      OutlinedButton.icon(
                        onPressed: () => _editAction(),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: Text(tr('report.add_action')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: pal.gold,
                          side: BorderSide(color: pal.goldBorder),
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                Center(
                  child: Text(
                    tr('report.more_soon'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: pal.muted, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),

          // ---------- الشريط الثابت تحت ----------
          _BottomBar(
            onDraft: d.resubmitId == null ? _saveDraft : null,
    onReview: _review,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// قطع خاصة بالنموذج
// ============================================================

/// لا اتصال: القوائم من النسخة المحفوظة
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: pal.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: pal.goldBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: pal.gold, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('report.offline_lists'),
              style: TextStyle(color: pal.text, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// المجال: سلامة / صحة / بيئة (FR-12)
class _DomainPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _DomainPicker({required this.value, required this.onChanged});

  static const _options = [
    ('Safety', 'pillar.safety', Icons.health_and_safety_outlined),
    ('Health', 'pillar.health', Icons.favorite_border_rounded),
    ('Environment', 'pillar.environment', Icons.eco_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: ChoiceBox(
              selected: value == _options[i].$1,
              label: tr(_options[i].$2),
              icon: _options[i].$3,
              onTap: () => onChanged(_options[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

/// إجراء مضاف: وصفه، نوعه، جهته، موعده. الضغط يعدّله
class _ActionTile extends StatelessWidget {
  final ActionDraft action;
  final String departmentName;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ActionTile({
    required this.action,
    required this.departmentName,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final due = action.dueDate == null
        ? '—'
        : DateFormat('yyyy-MM-dd').format(action.dueDate!);
    return Material(
      color: pal.dark
          ? Colors.white.withValues(alpha: 0.03)
          : const Color(0xFFF7F8FA),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: pal.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                action.type == 'Corrective'
                    ? Icons.build_outlined
                    : Icons.shield_outlined,
                color: pal.gold,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.description,
                      style: TextStyle(
                        color: pal.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tr('action.${action.type}')} · $departmentName · $due',
                      style: TextStyle(color: pal.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: tr('common.delete'),
                icon: const Icon(Icons.delete_outline_rounded,
                    color: kErr, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «حفظ مسودة» و«مراجعة قبل الإرسال»
class _BottomBar extends StatelessWidget {
  final VoidCallback? onDraft; // null في التعديل: بلا مسودة
  final VoidCallback onReview;

  const _BottomBar({required this.onDraft, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: pal.bg,
        border: Border(top: BorderSide(color: pal.border)),
      ),
      child: Row(
          children: [
          if (onDraft != null) ...[
    Expanded(
    child: SizedBox(
    height: 50,
      child: OutlinedButton(
                onPressed: onDraft,
                style: OutlinedButton.styleFrom(
                  foregroundColor: pal.text,
                  side: BorderSide(color: pal.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  tr('report.save_draft'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: onReview,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBronze,
                  foregroundColor: kBronzeInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  tr('report.review'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}