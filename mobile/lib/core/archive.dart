import 'api.dart';

/// بلاغ مؤرشف (GET /archive/cases)
class ArchivedCase {
  final int id;
  final String referenceNo;
  final String type;
  final String title;
  final String location;
  final String? eventDate;
  final int? riskScore;
  final String? riskLevel;

  const ArchivedCase({
    required this.id,
    required this.referenceNo,
    required this.type,
    required this.title,
    required this.location,
    this.eventDate,
    this.riskScore,
    this.riskLevel,
  });

  factory ArchivedCase.fromJson(Map<String, dynamic> j) => ArchivedCase(
    id: (j['id'] as num).toInt(),
    referenceNo: j['reference_no']?.toString() ?? '—',
    type: j['case_type_code']?.toString() ?? '',
    title: j['title']?.toString() ?? '',
    location: j['location']?.toString() ?? '',
    eventDate: j['event_date']?.toString(),
    riskScore: (j['risk_score'] as num?)?.toInt(),
    riskLevel: j['risk_level']?.toString(),
  );
}

/// تقرير مؤرشف (GET /archive/reports): weekly / monthly / legacy (PDF)
class ArchivedReport {
  final String kind;
  final int id;
  final String title;
  final String period;
  final int? year;
  final String? url; // ملف PDF للتقارير السابقة فقط

  const ArchivedReport({
    required this.kind,
    required this.id,
    required this.title,
    required this.period,
    this.year,
    this.url,
  });

  factory ArchivedReport.fromJson(Map<String, dynamic> j) => ArchivedReport(
    kind: j['kind']?.toString() ?? '',
    id: (j['id'] as num).toInt(),
    title: j['title']?.toString() ?? '—',
    period: j['period']?.toString() ?? '',
    year: (j['year'] as num?)?.toInt(),
    url: j['url']?.toString(),
  );
}

List<int> _years(Object? v) =>
    (v as List? ?? const []).map((e) => (e as num).toInt()).toList();

/// الأرشيف للقراءة فقط (UC-25، FR-100، FR-101)
class Archive {
  Archive._();

  /// صفحة من البلاغات المؤرشفة + السنوات + آخر صفحة
  static Future<(List<ArchivedCase>, List<int>, int)> cases({
    String q = '',
    int? year,
    int page = 1,
  }) async {
    final res = await Api.dio.get('/archive/cases', queryParameters: {
      if (q.isNotEmpty) 'q': q,
      if (year != null) 'year': year,
      'page': page,
    });
    final d = Map<String, dynamic>.from(res.data as Map);
    final items = (d['data'] as List? ?? const [])
        .map((e) => ArchivedCase.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return (items, _years(d['years']), (d['last_page'] as num?)?.toInt() ?? 1);
  }

  /// كل التقارير المؤرشفة + السنوات
  static Future<(List<ArchivedReport>, List<int>)> reports({
    String q = '',
    int? year,
  }) async {
    final res = await Api.dio.get('/archive/reports', queryParameters: {
      if (q.isNotEmpty) 'q': q,
      if (year != null) 'year': year,
    });
    final d = Map<String, dynamic>.from(res.data as Map);
    final items = (d['items'] as List? ?? const [])
        .map((e) => ArchivedReport.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return (items, _years(d['years']));
  }

  /// رابط كامل لملف على الخادم (مثل /storage/legacy/x.pdf)
  static String fullUrl(String url) {
    if (url.startsWith('http')) return url;
    final base = Api.dio.options.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return '$base${url.startsWith('/') ? '' : '/'}$url';
  }
}