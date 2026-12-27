import 'package:dio/dio.dart';

import 'api.dart';
import 'auth.dart';
import 'weekly_reports.dart' show BriefRow, ReportExists;

/// التقرير الشهري للحقل (UC-36، FR-55 إلى FR-64):
/// النماذج + الاتصال بالخادم (/monthly-reports).
/// مصدر كل سطر: M يدوي، W من الأسبوعي المعتمد، R من البلاغات، C محسوب.

/// سطر في قائمة التقارير (GET /monthly-reports)
class MonthlyItem {
  final int id;
  final String referenceNo; // A100-M11-2026
  final String month; // 2026-11
  final String dueDate; // يوم 5 من الشهر التالي
  final String stage;
  final String status; // draft | late | returned | sent
  final String? returnReason;

  const MonthlyItem({
    required this.id,
    required this.referenceNo,
    required this.month,
    required this.dueDate,
    required this.stage,
    required this.status,
    this.returnReason,
  });

  factory MonthlyItem.fromJson(Map<String, dynamic> j) => MonthlyItem(
    id: (j['id'] as num).toInt(),
    referenceNo: j['reference_no']?.toString() ?? '—',
    month: j['month'].toString(),
    dueDate: j['due_date'].toString(),
    stage: j['stage'].toString(),
    status: j['status'].toString(),
    returnReason: j['return_reason']?.toString(),
  );
}

class MonthlyList {
  final List<MonthlyItem> items;
  final Map<String, int> counts; // all, draft, late, returned, sent

  const MonthlyList(this.items, this.counts);
}

/// أسبوع ينتهي في الشهر (FR-58) وحالة تقريره
class MonthWeek {
  final String periodFrom;
  final String periodTo;
  final String? referenceNo; // null = لم يُنشأ تقرير للأسبوع
  final String? stage;
  final bool approved;

  const MonthWeek({
    required this.periodFrom,
    required this.periodTo,
    required this.referenceNo,
    required this.stage,
    required this.approved,
  });

  factory MonthWeek.fromJson(Map<String, dynamic> j) => MonthWeek(
    periodFrom: j['period_from'].toString(),
    periodTo: j['period_to'].toString(),
    referenceNo: j['reference_no']?.toString(),
    stage: j['stage']?.toString(),
    approved: j['approved'] == true,
  );
}

/// الشهر قبل الإنشاء (GET /monthly-reports/period)
class MonthPeriod {
  final String month;
  final String dueDate;
  final bool isLate;
  final String referenceNo;
  final int? existingId; // للشهر تقرير من قبل (FR-56)
  final List<MonthWeek> weeks;

  const MonthPeriod({
    required this.month,
    required this.dueDate,
    required this.isLate,
    required this.referenceNo,
    required this.existingId,
    required this.weeks,
  });

  /// أسابيع لم يكتمل اعتماد تقاريرها (مسار 2أ)
  List<MonthWeek> get pendingWeeks => weeks.where((w) => !w.approved).toList();

  factory MonthPeriod.fromJson(Map<String, dynamic> j) => MonthPeriod(
    month: j['month'].toString(),
    dueDate: j['due_date'].toString(),
    isLate: j['is_late'] == true,
    referenceNo: j['reference_no'].toString(),
    existingId: (j['existing_id'] as num?)?.toInt(),
    weeks: _list(j['weeks']).map(MonthWeek.fromJson).toList(),
  );
}

/// سطر في قسم: المفتاح، الاسم كما في ملف الشركة، المصدر، وهل هو عدد صحيح
class MRow {
  final String key;
  final String label;
  final String source; // M | W | R | C
  final bool integer;

  const MRow(this.key, this.label, this.source, this.integer);

  bool get manual => source == 'M';

  factory MRow.fromJson(Map<String, dynamic> j) => MRow(
    j['key'].toString(),
    j['label'].toString(),
    j['source'].toString(),
    j['integer'] == true,
  );
}

/// قسم بترتيب ملف «Site HSE Monthly Figures»
class MSection {
  final String key;
  final String title;
  final List<MRow> rows;

  const MSection(this.key, this.title, this.rows);

  bool get hasManual => rows.any((r) => r.manual);

  factory MSection.fromJson(Map<String, dynamic> j) => MSection(
    j['key'].toString(),
    j['title'].toString(),
    _list(j['rows']).map(MRow.fromJson).toList(),
  );
}

class MonthlyReport {
  final int id;
  final String referenceNo;
  final String siteCode;
  final String month;
  final String dueDate;
  final bool isLate;
  final String stage;
  final String status;
  final bool editable;
  final String? lateReason;
  final String? returnReason;
  String activitiesSummary;
  String pendingIssues;
  final List<MSection> schema;

  /// «القسم.السطر» ← رقم أو null. الأرقام اليدوية تُعدَّل هنا قبل الحفظ
  final Map<String, num?> values;

  /// FR-62: «القسم.السطر» ← رمز الخطأ (empty، hot_over_total، ...)
  final Map<String, String> errors;

  /// FR-63: «القسم.السطر» ← رمز التنبيه (changed_50، ...)
  final Map<String, String> flags;

  /// سبب كل تنبيه، يكتبه الأخصائي
  final Map<String, String> flagReasons;
  final List<MonthWeek> weeks;
  final List<BriefRow> brief; // حوادث الشهر INC وNM

  MonthlyReport({
    required this.id,
    required this.referenceNo,
    required this.siteCode,
    required this.month,
    required this.dueDate,
    required this.isLate,
    required this.stage,
    required this.status,
    required this.editable,
    required this.lateReason,
    required this.returnReason,
    required this.activitiesSummary,
    required this.pendingIssues,
    required this.schema,
    required this.values,
    required this.errors,
    required this.flags,
    required this.flagReasons,
    required this.weeks,
    required this.brief,
  });

  List<MonthWeek> get pendingWeeks => weeks.where((w) => !w.approved).toList();

  factory MonthlyReport.fromJson(Map<String, dynamic> j) => MonthlyReport(
    id: (j['id'] as num).toInt(),
    referenceNo: j['reference_no']?.toString() ?? '—',
    siteCode: j['site_code'].toString(),
    month: j['month'].toString(),
    dueDate: j['due_date'].toString(),
    isLate: j['is_late'] == true,
    stage: j['stage'].toString(),
    status: j['status'].toString(),
    editable: j['editable'] == true,
    lateReason: j['late_reason']?.toString(),
    returnReason: j['return_reason']?.toString(),
    activitiesSummary: j['activities_summary']?.toString() ?? '',
    pendingIssues: j['pending_issues']?.toString() ?? '',
    schema: _list(j['schema']).map(MSection.fromJson).toList(),
    values: _map(j['values']).map((k, v) => MapEntry(k, v as num?)),
    errors: _map(j['errors']).map((k, v) => MapEntry(k, v.toString())),
    flags: _map(j['flags']).map((k, v) => MapEntry(k, v.toString())),
    flagReasons: _map(j['flag_reasons']).map((k, v) => MapEntry(k, v.toString())),
    weeks: _list(j['weeks']).map(MonthWeek.fromJson).toList(),
    brief: _list(j['brief']).map(BriefRow.fromJson).toList(),
  );

  /// جسم الحفظ: الأرقام والأسباب متداخلة {"drills": {"planned": 2}}
  Map<String, dynamic> toSaveJson() {
    final manual = <String, Map<String, num?>>{};
    for (final s in schema) {
      for (final r in s.rows.where((r) => r.manual)) {
        (manual[s.key] ??= {})[r.key] = values['${s.key}.${r.key}'];
      }
    }
    final reasons = <String, Map<String, String>>{};
    flagReasons.forEach((k, v) {
      final p = k.split('.');
      if (p.length == 2 && v.trim().isNotEmpty) (reasons[p[0]] ??= {})[p[1]] = v;
    });
    return {
      'manual': manual,
      'activities_summary': activitiesSummary,
      'pending_issues': pendingIssues,
      'flag_reasons': reasons,
    };
  }
}

/// الإرسال رُفض (422): أرقام خاطئة، أو تنبيهات بلا سبب، أو سبب التأخير ناقص
class MonthlySubmitError implements Exception {
  final String? message;
  final Map<String, String> errors; // FR-62
  final List<String> flags; // FR-63 بلا سبب
  final bool lateReasonMissing;

  const MonthlySubmitError({
    this.message,
    this.errors = const {},
    this.flags = const [],
    this.lateReasonMissing = false,
  });
}

class MonthlyReports {
  static Future<MonthlyList> list() async {
      final res = await Api.dio.get((Auth.instance.user?.isSpecialist ?? true)
        ? '/monthly-reports'
        : '/review/monthly-reports');
    final items = _list(res.data['items']).map(MonthlyItem.fromJson).toList();
    final counts = _map(res.data['counts']).map((k, v) => MapEntry(k, (v as num).toInt()));
    return MonthlyList(items, counts);
  }

  /// month = YYYY-MM
  static Future<MonthPeriod> period(String month) async {
    final res = await Api.dio
        .get('/monthly-reports/period', queryParameters: {'month': month});
    return MonthPeriod.fromJson(res.data as Map<String, dynamic>);
  }

  /// إنشاء تقرير الشهر مسودة. يرمي ReportExists إذا للشهر تقرير
  static Future<MonthlyReport> create(String month) async {
    try {
      final res = await Api.dio.post('/monthly-reports', data: {'month': month});
      return MonthlyReport.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 409 && data is Map) {
        throw ReportExists(
          (data['existing_id'] as num?)?.toInt(),
          data['message']?.toString(),
        );
      }
      rethrow;
    }
  }

  static Future<MonthlyReport> get(int id) async {
       final res = await Api.dio.get((Auth.instance.user?.isSpecialist ?? true)
        ? '/monthly-reports/$id'
        : '/review/monthly-reports/$id');
    return MonthlyReport.fromJson(res.data as Map<String, dynamic>);
  }

  static Future<MonthlyReport> save(MonthlyReport r) async {
    final res = await Api.dio.put('/monthly-reports/${r.id}', data: r.toSaveJson());
    return MonthlyReport.fromJson(res.data as Map<String, dynamic>);
  }

  /// نص أنشطة الأسابيع المعتمدة لزر «تعبئة من الأسبوعي» (FR-60)
  static Future<String> weeklyActivities(int id) async {
    final res = await Api.dio.get('/monthly-reports/$id/weekly-activities');
    return res.data['text']?.toString() ?? '';
  }

  /// الإرسال لمنسق HSEQ – الحقل. يرمي MonthlySubmitError عند الرفض
  static Future<MonthlyReport> submit(int id, {String? lateReason}) async {
    try {
      final res = await Api.dio.post(
        '/monthly-reports/$id/submit',
        data: {if (lateReason != null) 'late_reason': lateReason},
      );
      return MonthlyReport.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 422 && data is Map) {
        final msg = data['message']?.toString();
        final errs = data['errors'];
        // سبب التأخير: {"errors": {"late_reason": ["..."]}}
        if (errs is Map && errs['late_reason'] is List) {
          throw MonthlySubmitError(message: msg, lateReasonMissing: true);
        }
        if (errs is Map) {
          throw MonthlySubmitError(
            message: msg,
            errors: errs.map((k, v) => MapEntry(k.toString(), v.toString())),
          );
        }
        if (data['flags'] is List) {
          throw MonthlySubmitError(
            message: msg,
            flags: (data['flags'] as List).map((e) => e.toString()).toList(),
          );
        }
      }
      rethrow;
    }
  }
}

// PHP يرسل المصفوفة الفارغة [] بدل {}، فنقبل الاثنين
Map<String, dynamic> _map(dynamic v) =>
    v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : <String, dynamic>{};

List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : [];