import 'package:dio/dio.dart';
import 'auth.dart';
import 'api.dart';

/// التقرير الأسبوعي للحقل (UC-17، FR-47 إلى FR-52):
/// النماذج + الاتصال بالخادم (/weekly-reports).

/// عنصر في قائمة مرتبة: مفتاح + اسم كما في نموذج الشركة
class KV {
  final String key;
  final String label;

  const KV(this.key, this.label);

  factory KV.fromJson(Map<String, dynamic> j) =>
      KV(j['key'].toString(), j['label'].toString());
}

/// سطر في قائمة التقارير (GET /weekly-reports)
class WeeklyItem {
  final int id;
  final String referenceNo; // MCX-W52-2026
  final int weekNo;
  final String periodFrom; // الأحد
  final String periodTo; // السبت
  final String dueDate; // آخر موعد للتسليم
  final String stage;
  final String status; // draft | late | returned | sent
  final String? returnReason;

  const WeeklyItem({
    required this.id,
    required this.referenceNo,
    required this.weekNo,
    required this.periodFrom,
    required this.periodTo,
    required this.dueDate,
    required this.stage,
    required this.status,
    this.returnReason,
  });

  factory WeeklyItem.fromJson(Map<String, dynamic> j) => WeeklyItem(
    id: (j['id'] as num).toInt(),
    referenceNo: j['reference_no']?.toString() ?? '—',
    weekNo: (j['week_no'] as num).toInt(),
    periodFrom: j['period_from'].toString(),
    periodTo: j['period_to'].toString(),
    dueDate: j['due_date'].toString(),
    stage: j['stage'].toString(),
    status: j['status'].toString(),
    returnReason: j['return_reason']?.toString(),
  );
}

/// القائمة + عدد كل حالة (للفلاتر)
class WeeklyList {
  final List<WeeklyItem> items;
  final Map<String, int> counts; // all, draft, late, returned, sent

  const WeeklyList(this.items, this.counts);
}

/// الأسبوع الذي يختاره الأخصائي قبل الإنشاء (GET /weekly-reports/period)
class PeriodInfo {
  final int weekNo;
  final int year;
  final String periodFrom;
  final String periodTo;
  final String dueDate;
  final bool isLate;
  final String referenceNo;
  final int? existingId; // للأسبوع تقرير من قبل (FR-51)

  const PeriodInfo({
    required this.weekNo,
    required this.year,
    required this.periodFrom,
    required this.periodTo,
    required this.dueDate,
    required this.isLate,
    required this.referenceNo,
    required this.existingId,
  });

  factory PeriodInfo.fromJson(Map<String, dynamic> j) => PeriodInfo(
    weekNo: (j['week_no'] as num).toInt(),
    year: (j['year'] as num).toInt(),
    periodFrom: j['period_from'].toString(),
    periodTo: j['period_to'].toString(),
    dueDate: j['due_date'].toString(),
    isLate: j['is_late'] == true,
    referenceNo: j['reference_no'].toString(),
    existingId: (j['existing_id'] as num?)?.toInt(),
  );
}

/// الإنشاء رُفض لأن للأسبوع تقريرًا (409): نفتح الموجود
class ReportExists implements Exception {
  final int? existingId;
  final String? message;

  const ReportExists(this.existingId, this.message);
}

/// جدول في قسم يدوي (صفوف × أعمدة)
class WTable {
  final String key;
  final String? title;
  final bool rowTotal; // عمود Total لكل صف (مثل قسم Health)
  final bool colTotal; // سطر Total أسفل الجدول (مثل Work Permit)
  final List<KV> rows;
  final List<KV> cols;

  const WTable({
    required this.key,
    required this.title,
    required this.rowTotal,
    required this.colTotal,
    required this.rows,
    required this.cols,
  });

  factory WTable.fromJson(Map<String, dynamic> j) => WTable(
    key: j['key'].toString(),
    title: j['title']?.toString(),
    rowTotal: j['row_total'] == true,
    colTotal: j['col_total'] == true,
    rows: (j['rows'] as List).map((e) => KV.fromJson(e)).toList(),
    cols: (j['cols'] as List).map((e) => KV.fromJson(e)).toList(),
  );
}

/// قسم يدوي (أبيض) بنفس رقمه في نموذج الشركة
class WSection {
  final String key;
  final int no;
  final String title;
  final List<WTable> tables;

  const WSection({
    required this.key,
    required this.no,
    required this.title,
    required this.tables,
  });

  factory WSection.fromJson(Map<String, dynamic> j) => WSection(
    key: j['key'].toString(),
    no: (j['no'] as num).toInt(),
    title: j['title'].toString(),
    tables: (j['tables'] as List).map((e) => WTable.fromJson(e)).toList(),
  );
}

/// سطر في القسم 8: معدات خارج الخدمة
class Equipment {
  String description;
  String outOfServiceDate; // YYYY-MM-DD
  String remarks;

  Equipment({
    this.description = '',
    this.outOfServiceDate = '',
    this.remarks = '',
  });

  factory Equipment.fromJson(Map<String, dynamic> j) => Equipment(
    description: j['description']?.toString() ?? '',
    outOfServiceDate: j['out_of_service_date']?.toString() ?? '',
    remarks: j['remarks']?.toString() ?? '',
  );

  Map<String, dynamic> toJson() => {
    'description': description.trim(),
    'out_of_service_date': outOfServiceDate,
    'remarks': remarks.trim(),
  };

  bool get isComplete =>
      description.trim().isNotEmpty &&
          outOfServiceDate.isNotEmpty &&
          remarks.trim().isNotEmpty;
}

/// سطر رقمي آلي (رمادي): الاسم من نموذج الشركة والقيمة من البلاغات
class AutoRow {
  final String key;
  final String label;
  final num? value; // null = لا تتوفر (تظهر «—»)

  const AutoRow(this.key, this.label, this.value);

  factory AutoRow.fromJson(Map<String, dynamic> j) =>
      AutoRow(j['key'].toString(), j['label'].toString(), j['value'] as num?);
}

/// حادث في القسم 10: ملخص الحوادث
class BriefRow {
  final String referenceNo;
  final String type; // INC أو NM
  final String date;
  final String? time;
  final String title;
  final String? description;

  const BriefRow({
    required this.referenceNo,
    required this.type,
    required this.date,
    required this.time,
    required this.title,
    required this.description,
  });

  factory BriefRow.fromJson(Map<String, dynamic> j) => BriefRow(
    referenceNo: j['reference_no']?.toString() ?? '—',
    type: j['type']?.toString() ?? '',
    date: j['date']?.toString() ?? '',
    time: j['time']?.toString(),
    title: j['title']?.toString() ?? '',
    description: j['description']?.toString(),
  );
}

/// الأقسام الآلية 1 و3 و10 (لا تُعدَّل في التطبيق)
class WeeklyAuto {
  final List<AutoRow> incidents; // 1. Incidents
  final List<AutoRow> accidents; // 1. Accidents
  final List<AutoRow> observations; // 1. Near Miss, Unsafe Act & Condition
  final List<AutoRow> environment; // 3. Environment
  final List<BriefRow> brief; // 10. Incidents brief

  const WeeklyAuto({
    required this.incidents,
    required this.accidents,
    required this.observations,
    required this.environment,
    required this.brief,
  });

  factory WeeklyAuto.fromJson(Map<String, dynamic> j) {
    List<AutoRow> rows(dynamic l) =>
        (l as List).map((e) => AutoRow.fromJson(e)).toList();
    final s = j['statistics'] as Map<String, dynamic>;
    return WeeklyAuto(
      incidents: rows(s['incidents']),
      accidents: rows(s['accidents']),
      observations: rows(s['observations']),
      environment: rows(j['environment']),
      brief: (j['incidents_brief'] as List)
          .map((e) => BriefRow.fromJson(e))
          .toList(),
    );
  }
}

/// التقرير الأسبوعي كاملًا كما يرجع من الخادم
class WeeklyReport {
  final int id;
  final String referenceNo;
  final int weekNo;
  final String siteCode;
  final String periodFrom;
  final String periodTo;
  final String dueDate;
  final bool isLate;
  final String stage;
  final String status; // draft | late | returned | sent
  final bool editable; // مسودة = يُعدَّل
  final String? lateReason;
  final String? returnReason; // سبب الإرجاع من المنسق
  final List<WSection> sections;
  final List<KV> activityParts;

  /// الأرقام اليدوية: القسم ← الجدول ← الصف ← العمود ← الرقم
  final Map<String, Map<String, Map<String, Map<String, int>>>> manual;
  final Map<String, String> activities; // القسم 9
  final List<Equipment> equipment; // القسم 8
  final WeeklyAuto auto;

  WeeklyReport({
    required this.id,
    required this.referenceNo,
    required this.weekNo,
    required this.siteCode,
    required this.periodFrom,
    required this.periodTo,
    required this.dueDate,
    required this.isLate,
    required this.stage,
    required this.status,
    required this.editable,
    required this.lateReason,
    required this.returnReason,
    required this.sections,
    required this.activityParts,
    required this.manual,
    required this.activities,
    required this.equipment,
    required this.auto,
  });

  factory WeeklyReport.fromJson(Map<String, dynamic> j) {
    final schema = j['schema'] as Map<String, dynamic>;

    // الأرقام: تحويل كل مستوى إلى Map بمفاتيح نصية وأرقام صحيحة
    final manual = <String, Map<String, Map<String, Map<String, int>>>>{};
    (j['manual'] as Map<String, dynamic>).forEach((s, tables) {
      manual[s] = {};
      (tables as Map<String, dynamic>).forEach((t, rows) {
        manual[s]![t] = {};
        (rows as Map<String, dynamic>).forEach((r, cols) {
          manual[s]![t]![r] = (cols as Map<String, dynamic>)
              .map((c, v) => MapEntry(c, (v as num?)?.toInt() ?? 0));
        });
      });
    });

    return WeeklyReport(
      id: (j['id'] as num).toInt(),
      referenceNo: j['reference_no']?.toString() ?? '—',
      weekNo: (j['week_no'] as num).toInt(),
      siteCode: j['site_code'].toString(),
      periodFrom: j['period_from'].toString(),
      periodTo: j['period_to'].toString(),
      dueDate: j['due_date'].toString(),
      isLate: j['is_late'] == true,
      stage: j['stage'].toString(),
      status: j['status'].toString(),
      editable: j['editable'] == true,
      lateReason: j['late_reason']?.toString(),
      returnReason: j['return_reason']?.toString(),
      sections: (schema['sections'] as List)
          .map((e) => WSection.fromJson(e))
          .toList(),
      activityParts: (schema['activity_parts'] as List)
          .map((e) => KV.fromJson(e))
          .toList(),
      manual: manual,
      activities: (j['activities'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v?.toString() ?? '')),
      equipment: (j['equipment'] as List)
          .map((e) => Equipment.fromJson(e))
          .toList(),
      auto: WeeklyAuto.fromJson(j['auto'] as Map<String, dynamic>),
    );
  }

  int value(String s, String t, String r, String c) =>
      manual[s]?[t]?[r]?[c] ?? 0;

  void setValue(String s, String t, String r, String c, int v) {
    manual.putIfAbsent(s, () => {});
    manual[s]!.putIfAbsent(t, () => {});
    manual[s]![t]!.putIfAbsent(r, () => {});
    manual[s]![t]![r]![c] = v;
  }

  /// مجموع صف (عمود Total)
  int rowTotal(String s, WTable t, String r) =>
      t.cols.fold(0, (sum, c) => sum + value(s, t.key, r, c.key));

  /// مجموع عمود (سطر Total)
  int colTotal(String s, WTable t, String c) =>
      t.rows.fold(0, (sum, r) => sum + value(s, t.key, r.key, c));

  /// القسم 9 فارغ؟ (لا يُرسل التقرير وهو فارغ، FR-49)
  bool get activitiesEmpty =>
      activities.values.every((v) => v.trim().isEmpty);

  /// مرجع: رجع لمرحلة المسودة ومعه سبب من المنسق
  bool get isReturned =>
      stage == 'Draft' && (returnReason?.trim().isNotEmpty ?? false);

  /// ما يُرسل عند الحفظ (PUT)
  Map<String, dynamic> toSaveJson() => {
    ...manual,
    'activities': activities,
    'equipment': equipment.map((e) => e.toJson()).toList(),
  };
}

/// الاتصال بالخادم
class WeeklyReports {
  WeeklyReports._();

  /// تقارير الحقل التي أُنشئت (الأحدث أولًا) + عدد كل حالة
  static Future<WeeklyList> list() async {
      final res = await Api.dio.get((Auth.instance.user?.isSpecialist ?? true)
        ? '/weekly-reports'
        : '/review/weekly-reports');
    final items = (res.data['items'] as List)
        .map((e) => WeeklyItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final counts = (res.data['counts'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toInt()));
    return WeeklyList(items, counts);
  }

  /// الأسبوع الذي فيه هذا اليوم (date = YYYY-MM-DD)
  static Future<PeriodInfo> period(String date) async {
    final res = await Api.dio
        .get('/weekly-reports/period', queryParameters: {'date': date});
    return PeriodInfo.fromJson(res.data as Map<String, dynamic>);
  }

  /// إنشاء تقرير الأسبوع مسودة. يرمي ReportExists إذا للأسبوع تقرير
  static Future<WeeklyReport> create(String date) async {
    try {
      final res = await Api.dio.post('/weekly-reports', data: {'date': date});
      return WeeklyReport.fromJson(res.data as Map<String, dynamic>);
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

  /// التقرير كاملًا
  static Future<WeeklyReport> get(int id) async {
    final res = await Api.dio.get((Auth.instance.user?.isSpecialist ?? true)
        ? '/weekly-reports/$id'
        : '/review/weekly-reports/$id');
    return WeeklyReport.fromJson(res.data as Map<String, dynamic>);
  }

  /// حفظ المسودة
  static Future<WeeklyReport> save(WeeklyReport r) async {
    final res = await Api.dio.put('/weekly-reports/${r.id}', data: r.toSaveJson());
    return WeeklyReport.fromJson(res.data as Map<String, dynamic>);
  }

  /// الإرسال لمنسق HSEQ – الحقل (lateReason مطلوب إذا فات الموعد)
  static Future<WeeklyReport> submit(int id, {String? lateReason}) async {
    final res = await Api.dio.post(
      '/weekly-reports/$id/submit',
      data: {if (lateReason != null) 'late_reason': lateReason},
    );
    return WeeklyReport.fromJson(res.data as Map<String, dynamic>);
  }
}