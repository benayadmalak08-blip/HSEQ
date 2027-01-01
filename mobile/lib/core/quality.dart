import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

/// وحدة الجودة لمنسق HSEQ – الحقل (UC-19، UC-31، UC-32، UC-55، UC-30)
/// المراحل: SiteCoordinator (مُرجَع) ← QualityReview ← ManagerApproval ← Closed
/// وحالة عدم المطابقة بعد الاعتماد: InExecution حتى يقفل المنسق إجراءها.

DateTime? _date(dynamic v) =>
    v == null || '$v'.isEmpty ? null : DateTime.tryParse('$v');

/// حالة عدم مطابقة مختصرة (في قائمة التدقيقات وتفاصيل التدقيق)
class NcrSummary {
  final int id;
  final String referenceNo;
  final String title;
  final String? classification; // Major | Minor | Observation (القديمة null)
  final String stage;
  final DateTime? dueDate;
  final bool isLate;
  final String? returnReason;

  const NcrSummary({
    required this.id,
    required this.referenceNo,
    required this.title,
    this.classification,
    required this.stage,
    required this.dueDate,
    required this.isLate,
    required this.returnReason,
  });

  factory NcrSummary.fromJson(Map<String, dynamic> j) => NcrSummary(
        id: (j['id'] as num).toInt(),
        referenceNo: '${j['reference_no'] ?? '—'}',
        title: '${j['title'] ?? ''}',
        classification: j['classification']?.toString(),
        stage: '${j['stage']}',
        dueDate: _date(j['due_date']),
        isLate: j['is_late'] == true,
        returnReason: j['return_reason']?.toString(),
      );

  bool get returned => stage == 'SiteCoordinator';
}

/// تدقيق (القائمة والتفاصيل)
class Audit {
  final int id;
  final String referenceNo;
  final String type; // Internal | External
  final String? discipline; // Safety | Health | Environment | ProcessSafety | Quality | Integrated
  final String? auditee; // Company | Contractor
  final String topic;
  final DateTime? auditDate;
  final String stage;
  final String? returnReason;
  final String team; // في التفاصيل فقط
  final String result; // في التفاصيل فقط
  final String? createdBy;
  final bool editable; // مُرجَع للتصحيح
  final bool canAddNcr; // التدقيق لم يُغلق
  final List<NcrSummary> ncrs;

  const Audit({
    required this.id,
    required this.referenceNo,
    required this.type,
    required this.discipline,
    required this.auditee,
    required this.topic,
    required this.auditDate,
    required this.stage,
    required this.returnReason,
    required this.team,
    required this.result,
    required this.createdBy,
    required this.editable,
    required this.canAddNcr,
    required this.ncrs,
  });

  factory Audit.fromJson(Map<String, dynamic> j) => Audit(
        id: (j['id'] as num).toInt(),
        referenceNo: '${j['reference_no'] ?? '—'}',
        type: '${j['type']}',
        discipline: j['discipline']?.toString(),
        auditee: j['auditee']?.toString(),
        topic: '${j['topic'] ?? ''}',
        auditDate: _date(j['audit_date']),
        stage: '${j['stage']}',
        returnReason: j['return_reason']?.toString(),
        team: '${j['team'] ?? ''}',
        result: '${j['result'] ?? ''}',
        createdBy: j['created_by']?.toString(),
        editable: j['editable'] == true,
        canAddNcr: j['can_add_ncr'] == true || (j['can_add_ncr'] == null && j['stage'] != 'Closed'),
        ncrs: (j['nonconformities'] as List? ?? const [])
            .map((e) => NcrSummary.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  bool get returned => stage == 'SiteCoordinator';
}

/// حالة عدم مطابقة كاملة (UC-55)
class Ncr {
  final int id;
  final String referenceNo;
  final String title;
  final String? classification; // Major | Minor | Observation — سجل الشركة F-122
  final String? location; // الموقع / المنطقة (اختياري)
  final String? equipmentTag; // رقم المعدة (اختياري)
  final String description;
  final String correctiveAction;
  final String? preventiveAction; // اختياري
  final int? departmentId;
  final String? department;
  final DateTime? ncDate;
  final DateTime? dueDate;
  final bool isLate;
  final String stage;
  final String? returnReason;
  final String? whatWasDone;
  final String? proofPhoto;
  final DateTime? closedAt;
  final String? lateReason;
  final bool editable;
  final bool canClose;
  final int auditId;
  final String auditRef;
  final String auditTopic;
  final String auditType;

  const Ncr({
    required this.id,
    required this.referenceNo,
    required this.title,
    this.classification,
    this.location,
    this.equipmentTag,
    required this.description,
    required this.correctiveAction,
    required this.preventiveAction,
    required this.departmentId,
    required this.department,
    required this.ncDate,
    required this.dueDate,
    required this.isLate,
    required this.stage,
    required this.returnReason,
    required this.whatWasDone,
    required this.proofPhoto,
    required this.closedAt,
    required this.lateReason,
    required this.editable,
    required this.canClose,
    required this.auditId,
    required this.auditRef,
    required this.auditTopic,
    required this.auditType,
  });

  factory Ncr.fromJson(Map<String, dynamic> j) {
    final a = Map<String, dynamic>.from(j['audit'] as Map? ?? const {});
    return Ncr(
      id: (j['id'] as num).toInt(),
      referenceNo: '${j['reference_no'] ?? '—'}',
      title: '${j['title'] ?? ''}',
      classification: j['classification']?.toString(),
      location: j['location']?.toString(),
      equipmentTag: j['equipment_tag']?.toString(),
      description: '${j['description'] ?? ''}',
      correctiveAction: '${j['corrective_action'] ?? ''}',
      preventiveAction: j['preventive_action']?.toString(),
      departmentId: (j['department_id'] as num?)?.toInt(),
      department: j['department']?.toString(),
      ncDate: _date(j['nc_date']),
      dueDate: _date(j['due_date']),
      isLate: j['is_late'] == true,
      stage: '${j['stage']}',
      returnReason: j['return_reason']?.toString(),
      whatWasDone: j['what_was_done']?.toString(),
      proofPhoto: j['proof_photo_path']?.toString(),
      closedAt: _date(j['closed_at']),
      lateReason: j['late_reason']?.toString(),
      editable: j['editable'] == true,
      canClose: j['can_close'] == true,
      auditId: (a['id'] as num?)?.toInt() ?? 0,
      auditRef: '${a['reference_no'] ?? '—'}',
      auditTopic: '${a['topic'] ?? ''}',
      auditType: '${a['type'] ?? ''}',
    );
  }

  bool get returned => stage == 'SiteCoordinator';
}

/// صفحة من قائمة التدقيقات
class AuditPage {
  final List<Audit> items;
  final int? nextPage;
  final QualityCounts counts;

  const AuditPage(this.items, this.nextPage, this.counts);
}

class QualityCounts {
  final int returned; // مُرجَع للتصحيح
  final int toClose; // حالات تنتظر إقفال إجرائها
  final int late; // حالات متأخرة

  const QualityCounts(this.returned, this.toClose, this.late);

  static const zero = QualityCounts(0, 0, 0);

  factory QualityCounts.fromJson(Map? j) => QualityCounts(
        int.tryParse('${j?['returned']}') ?? 0,
        int.tryParse('${j?['to_close']}') ?? 0,
        int.tryParse('${j?['late']}') ?? 0,
      );

  int get needsMe => returned + toClose;
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Quality {
  Quality._();

  /// UC-32: البحث برقم التدقيق أو الحالة أو العنوان، والتصفية حسب النوع والمرحلة
  static Future<AuditPage> list({
    String q = '',
    String? type,
    String? discipline,
    String? stage,
    int page = 1,
  }) async {
    final res = await Api.dio.get('/quality/audits', queryParameters: {
      if (q.trim().isNotEmpty) 'q': q.trim(),
      if (type != null) 'type': type,
      if (discipline != null) 'discipline': discipline,
      if (stage != null) 'stage': stage,
      'page': page,
    });
    final d = Map<String, dynamic>.from(res.data as Map);
    final counts = QualityCounts.fromJson(d['counts'] as Map?);
    QualityStore.instance._set(counts);
    return AuditPage(
      (d['items'] as List)
          .map((e) => Audit.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      (d['next_page'] as num?)?.toInt(),
      counts,
    );
  }

  static Future<Audit> audit(int id) async {
    final res = await Api.dio.get('/quality/audits/$id');
    return Audit.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  static Map<String, dynamic> _auditBody({
    required String type,
    required String discipline,
    required String auditee,
    required String topic,
    required String team,
    required DateTime date,
    required String result,
  }) =>
      {
        'type': type,
        'discipline': discipline,
        'auditee': auditee,
        'topic': topic.trim(),
        'team': team.trim(),
        'audit_date': _ymd(date),
        'result': result.trim(),
      };

  /// UC-19: تسجيل تدقيق (أو تصحيح المُرجَع لو id موجود)
  static Future<Audit> saveAudit({
    int? id,
    required String type,
    required String discipline,
    required String auditee,
    required String topic,
    required String team,
    required DateTime date,
    required String result,
  }) async {
    final body = _auditBody(
      type: type,
      discipline: discipline,
      auditee: auditee,
      topic: topic,
      team: team,
      date: date,
      result: result,
    );
    final res = id == null
        ? await Api.dio.post('/quality/audits', data: body)
        : await Api.dio.put('/quality/audits/$id', data: body);
    QualityStore.instance.refresh();
    return Audit.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  /// اقتراحات «الموقع» و«رقم المعدة» من حالات نفس الحقل (بلا اتصال: قوائم فاضية)
  static Future<({List<String> locations, List<String> equipment})> suggestions() async {
    try {
      final res = await Api.dio.get('/quality/suggestions');
      final d = Map<String, dynamic>.from(res.data as Map);
      List<String> list(dynamic v) => (v as List? ?? const []).map((e) => '$e').toList();
      return (locations: list(d['locations']), equipment: list(d['equipment']));
    } catch (_) {
      return (locations: const <String>[], equipment: const <String>[]);
    }
  }

  static Future<Ncr> ncr(int id) async {
    final res = await Api.dio.get('/quality/nonconformities/$id');
    return Ncr.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  /// UC-31: تسجيل حالة من تدقيق (أو تصحيح المُرجَعة لو id موجود)
  static Future<Ncr> saveNcr({
    int? id,
    int? auditId,
    required String title,
    required String classification,
    String? location,
    String? equipmentTag,
    required String description,
    required String correctiveAction,
    String? preventiveAction,
    required int departmentId,
    required DateTime ncDate,
    DateTime? dueDate,
  }) async {
    final body = {
      'title': title.trim(),
      'classification': classification,
      'location': (location ?? '').trim().isEmpty ? null : location!.trim(),
      'equipment_tag': (equipmentTag ?? '').trim().isEmpty ? null : equipmentTag!.trim(),
      'description': description.trim(),
      'corrective_action': correctiveAction.trim(),
      'preventive_action': (preventiveAction ?? '').trim().isEmpty ? null : preventiveAction!.trim(),
      'department_id': departmentId,
      'nc_date': _ymd(ncDate),
      'due_date': dueDate == null ? null : _ymd(dueDate),
    };
    final res = id == null
        ? await Api.dio.post('/quality/audits/$auditId/nonconformities', data: body)
        : await Api.dio.put('/quality/nonconformities/$id', data: body);
    QualityStore.instance.refresh();
    return Ncr.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  /// UC-30: إقفال الإجراء: ما تم + صورة إثبات (إجبارية) + سبب التأخير لو متأخرة
  static Future<Ncr> close({
    required int id,
    required String whatWasDone,
    required String photoPath,
    String? lateReason,
  }) async {
    final form = FormData.fromMap({
      'what_was_done': whatWasDone.trim(),
      'photo': await MultipartFile.fromFile(photoPath, filename: photoPath.split('/').last),
      if (lateReason != null && lateReason.trim().isNotEmpty) 'late_reason': lateReason.trim(),
    });
    final res = await Api.dio.post('/quality/nonconformities/$id/close', data: form);
    QualityStore.instance.refresh();
    return Ncr.fromJson(Map<String, dynamic>.from(res.data as Map));
  }
}

/// أرقام الجودة لرئيسية المنسق (المُرجَع + بانتظار الإقفال)
class QualityStore extends ChangeNotifier {
  QualityStore._();
  static final instance = QualityStore._();

  QualityCounts counts = QualityCounts.zero;

  void _set(QualityCounts c) {
    counts = c;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      final res = await Api.dio.get('/quality/audits', queryParameters: {'page': 1});
      _set(QualityCounts.fromJson((res.data as Map)['counts'] as Map?));
    } catch (_) {
      // بلا اتصال: تبقى الأرقام السابقة
    }
  }

  void clear() {
    counts = QualityCounts.zero;
    notifyListeners();
  }
}