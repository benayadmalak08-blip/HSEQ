import 'package:uuid/uuid.dart';

/// إجراء مقترح (UC-46): وصفه ونوعه والجهة المسؤولة وموعده.
/// يقابل عمود Corrective Action في سجل الشركة.
class ActionDraft {
  String description;
  String type; // Corrective أو Preventive
  int? departmentId;
  DateTime? dueDate;

  ActionDraft({
    this.description = '',
    this.type = 'Corrective',
    this.departmentId,
    this.dueDate,
  });

  ActionDraft copy() => ActionDraft(
    description: description,
    type: type,
    departmentId: departmentId,
    dueDate: dueDate,
  );

  Map<String, dynamic> toJson() => {
    'description': description,
    'type': type,
    'department_id': departmentId,
    'due_date': dueDate?.toIso8601String(),
  };

  factory ActionDraft.fromJson(Map<String, dynamic> j) => ActionDraft(
    description: j['description'] as String? ?? '',
    type: j['type'] as String? ?? 'Corrective',
    departmentId: j['department_id'] as int?,
    dueDate: DateTime.tryParse(j['due_date'] as String? ?? ''),
  );
}

/// تفاصيل الحادث (INC فقط): كينونة Incident Details في الـ SRS،
/// وأعمدة F-182 (Employee، Function، Incident، Classification، Type).
class IncidentDraft {
  // 1. نوع الحادث
  String? incidentType;
  double? qtyBbl; // Oil leak
  String? spilledMaterial; // Environmental incident
  double? gasMmscf; // Gas leak

  // 2. المصاب
  String? harmType; // None / Injury / OccupationalIllness
  String? injuredCategory; // Employee في F-182
  String? gradeOrClass; // Classification of incident
  String? injuryKind; // Type of incident
  int? lostDays;

  // 3. الإيقاف
  bool? causedShutdown;
  String shutdownType;
  double? shutdownHours;

  // 4. السبب
  String? function; // Function في F-182
  String? immediateCause;
  String causeExplanation;

  IncidentDraft({
    this.incidentType,
    this.qtyBbl,
    this.spilledMaterial,
    this.gasMmscf,
    this.harmType,
    this.injuredCategory,
    this.gradeOrClass,
    this.injuryKind,
    this.lostDays,
    this.causedShutdown,
    this.shutdownType = '',
    this.shutdownHours,
    this.function,
    this.immediateCause,
    this.causeExplanation = '',
  });

  bool get harmed => harmType == 'Injury' || harmType == 'OccupationalIllness';

  /// أيام العجز: إصابة LTI، أو مرض مهني «Lost Work Day Case» (نفس قاعدة الخادم)
  bool get needsDays =>
      (harmType == 'Injury' && gradeOrClass == 'LTI') ||
          (harmType == 'OccupationalIllness' &&
              gradeOrClass == 'Lost Work Day Case');

  /// LTI أو وفاة: تنبيه عاجل (FR-21)
  bool get isUrgent =>
      (harmType == 'Injury' &&
          (gradeOrClass == 'LTI' || gradeOrClass == 'FAT')) ||
          (harmType == 'OccupationalIllness' && gradeOrClass == 'Fatality');

  Map<String, dynamic> toJson() => {
    'incident_type': incidentType,
    'estimated_qty_bbl': qtyBbl,
    'spilled_material': spilledMaterial,
    'gas_qty_mmscf': gasMmscf,
    'harm_type': harmType,
    'injured_category': injuredCategory,
    'grade_or_class': gradeOrClass,
    'injury_kind': injuryKind,
    'lost_days': lostDays,
    'caused_shutdown': causedShutdown,
    'shutdown_type': shutdownType,
    'shutdown_hours': shutdownHours,
    'function': function,
    'immediate_cause': immediateCause,
    'cause_explanation': causeExplanation,
  };

  factory IncidentDraft.fromJson(Map<String, dynamic> j) => IncidentDraft(
    incidentType: j['incident_type'] as String?,
    qtyBbl: (j['estimated_qty_bbl'] as num?)?.toDouble(),
    spilledMaterial: j['spilled_material'] as String?,
    gasMmscf: (j['gas_qty_mmscf'] as num?)?.toDouble(),
    harmType: j['harm_type'] as String?,
    injuredCategory: j['injured_category'] as String?,
    gradeOrClass: j['grade_or_class'] as String?,
    injuryKind: j['injury_kind'] as String?,
    lostDays: j['lost_days'] as int?,
    causedShutdown: j['caused_shutdown'] as bool?,
    shutdownType: j['shutdown_type'] as String? ?? '',
    shutdownHours: (j['shutdown_hours'] as num?)?.toDouble(),
    function: j['function'] as String?,
    immediateCause: j['immediate_cause'] as String?,
    causeExplanation: j['cause_explanation'] as String? ?? '',
  );
}

/// بيانات البلاغ أثناء التعبئة. نفس أعمدة سجل الشركة
/// (HSE unsafe conditions, unsafe acts Register) بترتيبها.
class CaseDraft {
  /// معرّف محلي ثابت لهذا البلاغ، يمنع تكراره عند إعادة الإرسال (FR-24)
  final String clientId;

  /// UA أو UC أو NM أو INC (Event Type)
  final String type;

  String domain; // Safety / Health / Environment (FR-12)
  DateTime eventAt; // Date + Time (Hrs)
  double? lat; // إحداثيات البلاغ (FR-13)
  double? lng;
  String eventSite; // Event Site
  String location; // Location
  String equipment; // Equipment Involved
  String contractorName; // Contractors' Name
  String activity; // Activity
  int? eventDepartmentId; // DEPT (قسم الحدث)
  String title; // Brief Description
  String description; // وصف إضافي (اختياري)
  String potentialOutcome; // Potential Consequences
  String immediateAction; // الإجراء الفوري (اختياري)
  int? goldenRuleId; // HSE GOLDEN RULES (اختياري)
  int? departmentId; // الجهة المعنية (Responsible Department)
  int? likelihood; // الاحتمالية 1–5 (FR-15)
  int? severity; // الشدة 1–5 (FR-15)
  List<String> photos; // مسارات الصور على الهاتف (FR-14)
  List<ActionDraft> actions; // Corrective Action (FR-16)
  final IncidentDraft incident; // تفاصيل الحادث (INC فقط، FR-17)

  /// تعديل بلاغ مُرجَع: رقمه في الخادم (null = بلاغ جديد)
  int? resubmitId;

  /// صور الخادم اللي تبقى مع البلاغ (keep_photos)
  List<ServerPhoto> keepPhotos = [];

  CaseDraft._({
    required this.clientId,
    required this.type,
    required this.domain,
    required this.eventAt,
    this.lat,
    this.lng,
    this.eventSite = '',
    this.location = '',
    this.equipment = '',
    this.contractorName = '',
    this.activity = '',
    this.eventDepartmentId,
    this.title = '',
    this.description = '',
    this.potentialOutcome = '',
    this.immediateAction = '',
    this.goldenRuleId,
    this.departmentId,
    this.likelihood,
    this.severity,
    List<String>? photos,
    List<ActionDraft>? actions,
    IncidentDraft? incident,
  })  : photos = photos ?? [],
        actions = actions ?? [],
        incident = incident ?? IncidentDraft();

  /// بلاغ جديد: معرّف جديد، والوقت الآن
  factory CaseDraft.create(String type) => CaseDraft._(
    clientId: const Uuid().v4(),
    type: type,
    domain: 'Safety',
    eventAt: DateTime.now(),
  );
  /// بلاغ مُرجَع من GET /cases/mine/{id}: يُفتح للتعديل وإعادة الإرسال
  factory CaseDraft.fromServer(Map<String, dynamic> j) {
    String s(String k) => j[k]?.toString() ?? '';
    int? n(Object? v) => (v as num?)?.toInt();
    final time = j['event_time']?.toString() ?? '00:00';

    final d = CaseDraft._(
      clientId: const Uuid().v4(), // الخادم ما يستعملهاش في إعادة الإرسال
      type: s('type'),
      domain: j['domain']?.toString() ?? 'Safety',
      eventAt: DateTime.tryParse('${s('event_date')} $time') ?? DateTime.now(),
      lat: (j['latitude'] as num?)?.toDouble(),
      lng: (j['longitude'] as num?)?.toDouble(),
      eventSite: s('event_site'),
      location: s('location'),
      equipment: s('equipment'),
      contractorName: s('contractor_name'),
      activity: s('activity'),
      eventDepartmentId: n(j['event_department_id']),
      title: s('title'),
      description: s('description'),
      potentialOutcome: s('potential_outcome'),
      immediateAction: s('immediate_action'),
      goldenRuleId: n(j['golden_rule_id']),
      departmentId: n(j['concerned_department_id']),
      likelihood: n(j['likelihood']),
      severity: n(j['severity']),
      actions: (j['actions'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .map((a) => ActionDraft(
        description: a['description']?.toString() ?? '',
        type: a['type']?.toString() ?? 'Corrective',
        departmentId: n(a['department_id']),
        dueDate: DateTime.tryParse(a['due_date']?.toString() ?? ''),
      ))
          .toList(),
      incident: j['incident'] is Map
          ? IncidentDraft.fromJson(Map<String, dynamic>.from(j['incident'] as Map))
          : null,
    );
    d.resubmitId = n(j['id']);
    d.keepPhotos = (j['photo_items'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .map((p) => ServerPhoto(n(p['id'])!, p['path'].toString()))
        .toList();
    return d;
  }

  /// مستوى الخطورة حسب الملحق (أ): منخفض 1–4، متوسط 5–10، عالٍ 12–25
  int? get riskScore =>
      (likelihood == null || severity == null) ? null : likelihood! * severity!;

  Map<String, dynamic> toJson() => {
    'client_id': clientId,
    'type': type,
    'domain': domain,
    'event_at': eventAt.toIso8601String(),
    'lat': lat,
    'lng': lng,
    'event_site': eventSite,
    'location': location,
    'equipment': equipment,
    'contractor_name': contractorName,
    'activity': activity,
    'event_department_id': eventDepartmentId,
    'title': title,
    'description': description,
    'potential_outcome': potentialOutcome,
    'immediate_action': immediateAction,
    'golden_rule_id': goldenRuleId,
    'department_id': departmentId,
    'likelihood': likelihood,
    'severity': severity,
    'photos': photos,
    'actions': actions.map((a) => a.toJson()).toList(),
    'incident': incident.toJson(),
  };

  factory CaseDraft.fromJson(Map<String, dynamic> j) => CaseDraft._(
    clientId: j['client_id'] as String,
    type: j['type'] as String,
    domain: j['domain'] as String? ?? 'Safety',
    eventAt: DateTime.tryParse(j['event_at'] as String? ?? '') ??
        DateTime.now(),
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
    eventSite: j['event_site'] as String? ?? '',
    location: j['location'] as String? ?? '',
    equipment: j['equipment'] as String? ?? '',
    contractorName: j['contractor_name'] as String? ?? '',
    activity: j['activity'] as String? ?? '',
    eventDepartmentId: j['event_department_id'] as int?,
    title: j['title'] as String? ?? '',
    description: j['description'] as String? ?? '',
    potentialOutcome: j['potential_outcome'] as String? ?? '',
    immediateAction: j['immediate_action'] as String? ?? '',
    goldenRuleId: j['golden_rule_id'] as int?,
    departmentId: j['department_id'] as int?,
    likelihood: j['likelihood'] as int?,
    severity: j['severity'] as int?,
    photos: (j['photos'] as List? ?? const [])
        .map((e) => e.toString())
        .toList(),
    actions: (j['actions'] as List? ?? const [])
        .map((e) => ActionDraft.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    incident: j['incident'] is Map
        ? IncidentDraft.fromJson(
        Map<String, dynamic>.from(j['incident'] as Map))
        : null,
  );
}

/// صورة محفوظة في الخادم (لتعديل بلاغ مُرجَع)
class ServerPhoto {
  final int id;
  final String path; // مسار في storage
  const ServerPhoto(this.id, this.path);
}