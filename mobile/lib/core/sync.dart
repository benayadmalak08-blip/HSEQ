import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/strings.dart';
import '../screens/report/case_draft.dart';
import 'api.dart';
import 'auth.dart';
import 'drafts.dart';
import 'my_cases.dart';
import 'push.dart';

/// إرسال بلاغ إلى POST /api/cases (من المراجعة، ومن المزامنة)
class CaseSender {
  CaseSender._();

  static String _date(DateTime v) => DateFormat('yyyy-MM-dd').format(v);

  // نفس أسماء الحقول في العقد (api-contract.md)
  static Future<FormData> form(CaseDraft d) async {
    final isInc = d.type == 'INC';
    final form = FormData();
    void field(String k, Object? v) {
      if (v == null) return;
      final s = v.toString();
      if (s.trim().isEmpty) return;
      form.fields.add(MapEntry(k, s));
    }

    field('client_id', d.clientId);
    field('case_type_code', d.type);
    field('domain', d.domain);
    field('event_date', _date(d.eventAt));
    field('event_time', DateFormat('HH:mm').format(d.eventAt));
    field('lat', d.lat);
    field('lng', d.lng);
    field('event_site', d.eventSite.trim());
    field('location', d.location.trim());
    field('equipment', d.equipment.trim());
    field('contractor_name', d.contractorName.trim());
    field('activity', d.activity.trim());
    field('title', d.title.trim());
    field('description', d.description.trim());
    if (!isInc) field('potential_outcome', d.potentialOutcome.trim());
    field('immediate_action', d.immediateAction.trim());
    field('golden_rule_id', d.goldenRuleId);
    field('concerned_department_id', d.departmentId);
    field('event_department_id', d.eventDepartmentId);
    field('likelihood', d.likelihood);
    field('severity', d.severity);
    // تفاصيل الحادث (FR-17): الحقول المنطبقة فقط
    if (isInc) {
      final inc = d.incident;
      field('incident[incident_type]', inc.incidentType);
      if (inc.incidentType == 'Oil leak') {
        field('incident[estimated_qty_bbl]', inc.qtyBbl);
      }
      if (inc.incidentType == 'Environmental incident') {
        field('incident[spilled_material]', inc.spilledMaterial);
      }
      if (inc.incidentType == 'Gas leak') {
        field('incident[gas_qty_mmscf]', inc.gasMmscf);
      }
      field('incident[harm_type]', inc.harmType);
      if (inc.harmed) {
        field('incident[injured_category]', inc.injuredCategory);
        field('incident[grade_or_class]', inc.gradeOrClass);
        field('incident[injury_kind]', inc.injuryKind);
        if (inc.needsDays) field('incident[lost_days]', inc.lostDays);
      }
      if (inc.causedShutdown != null) {
        field('incident[caused_shutdown]', inc.causedShutdown! ? '1' : '0');
      }
      if (inc.causedShutdown == true) {
        field('incident[shutdown_type]', inc.shutdownType.trim());
        field('incident[shutdown_hours]', inc.shutdownHours);
      }
      field('incident[function]', inc.function);
      field('incident[immediate_cause]', inc.immediateCause);
      field('incident[cause_explanation]', inc.causeExplanation.trim());
    }
    for (var i = 0; i < d.actions.length; i++) {
      final a = d.actions[i];
      field('actions[$i][description]', a.description.trim());
      field('actions[$i][type]', a.type);
      field('actions[$i][department_id]', a.departmentId);
      if (a.dueDate != null) field('actions[$i][due_date]', _date(a.dueDate!));
    }

    for (final path in d.photos) {
      form.files.add(MapEntry(
        'photos[]',
        await MultipartFile.fromFile(path, filename: path.split('/').last),
      ));
    }
    return form;
  }
  /// إعادة إرسال بلاغ مُرجَع: POST /cases/mine/{id}/resubmit
  /// الصور القديمة اللي ما انشالتش تمشي كـ keep_photos[]، والجديدة كـ photos[]
  static Future<Map<String, dynamic>> resubmit(CaseDraft d) async {
    final f = await form(d);
    for (final p in d.keepPhotos) {
      f.fields.add(MapEntry('keep_photos[]', '${p.id}'));
    }
    final res = await Api.dio.post(
      '/cases/mine/${d.resubmitId}/resubmit',
      data: f,
    );
    return Map<String, dynamic>.from(res.data as Map);
  }
  /// يرجع رد الخادم: reference_no، risk_level...
  static Future<Map<String, dynamic>> send(CaseDraft d) async {
    final res = await Api.dio.post('/cases', data: await form(d));
    return Map<String, dynamic>.from(res.data as Map);
  }
}

/// المزامنة (FR-23، FR-24، FR-25): البلاغات «بانتظار المزامنة» تُرسل
/// تلقائيًا عند عودة الاتصال، بترتيب تسجيلها، مرة واحدة لكل بلاغ.
class Sync {
  Sync._();
  static final Sync instance = Sync._();

  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _running = false;

  /// تُستدعى مرة بعد استعادة الجلسة في main.dart
  void start() {
    _sub ??= Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) syncNow();
    });
    Auth.instance.addListener(_onAuth);
    _onAuth();
  }

  void _onAuth() {
    Drafts.instance.load().then((_) => syncNow());
  }

  Future<void> syncNow() async {
    if (_running || !Auth.instance.loggedIn) return;
    _running = true;
    try {
      await Drafts.instance.load();
      for (final item in List.of(Drafts.instance.pending)) {
        try {
          final r = await CaseSender.send(item.draft);
          await Drafts.instance.remove(item.clientId);
          MyCases.instance.refresh();
          _tell(tr('sync.sent')
              .replaceAll('{ref}', r['reference_no']?.toString() ?? '—'));
        } catch (e) {
          // لا اتصال أو انتهت الجلسة: نحاول لاحقًا بنفس الترتيب
          if (Api.isNetworkError(e) || Api.statusCode(e) == 401) break;
          // الخادم رفض: يرجع مسودة بالسبب، فيصحّحه الأخصائي
          await Drafts.instance.save(
            item.draft,
            'draft',
            error: Api.serverMessage(e) ?? tr('login.error_generic'),
          );
        }
      }
    } finally {
      _running = false;
    }
  }

  void _tell(String text) {
    Push.messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 5)),
    );
  }
}