import 'package:flutter/foundation.dart';

import 'api.dart';

/// رابط ملف محفوظ في الخادم (storage/...)
String storageUrl(String path) {
  if (path.startsWith('http')) return path;
  final base = Api.dio.options.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
  return '$base/storage/$path';
}

/// بلاغ مرسل كما يرجع من GET /cases/mine
class CaseSummary {
  final int id;
  final String referenceNo;
  final String type;
  final String title;
  final String stage;
  final String? eventDate;
  final int riskScore;
  final String riskLevel;
  final String? firstPhoto; // أول صورة للبلاغ إن وُجدت
  final String? returnReason; // سبب الإرجاع (لو البلاغ مُرجَع)

  /// مُرجَع للأخصائي: مسودة ومعها سبب إرجاع
  bool get isReturned => stage == 'Draft' && (returnReason ?? '').isNotEmpty;

  const CaseSummary({
    required this.id,
    required this.referenceNo,
    required this.type,
    required this.title,
    required this.stage,
    required this.eventDate,
    required this.riskScore,
    required this.riskLevel,
    this.firstPhoto,
    this.returnReason,
  });

  factory CaseSummary.fromJson(Map<String, dynamic> j) => CaseSummary(
    id: (j['id'] as num).toInt(),
    referenceNo: j['reference_no']?.toString() ?? '—',
    type: j['case_type_code']?.toString() ?? '',
    title: j['title']?.toString() ?? '',
    stage: j['stage']?.toString() ?? '',
    eventDate: j['event_date']?.toString(),
    riskScore: (j['risk_score'] as num?)?.toInt() ?? 0,
    riskLevel: j['risk_level']?.toString() ?? 'Low',
    firstPhoto: j['first_photo']?.toString(),
    returnReason: j['return_reason']?.toString(),
  );
}

/// بلاغات المستخدم المرسلة (FR-25): الرئيسية وخانة «البلاغات» تستمع لها
class MyCases extends ChangeNotifier {
  MyCases._();
  static final MyCases instance = MyCases._();

  final List<CaseSummary> items = [];
  int total = 0; // العدد الكلي
  int _page = 0;
  int _lastPage = 1;
  bool loading = false;
  bool loaded = false; // تحمّلت مرة على الأقل
  Object? error;

  bool get hasMore => _page < _lastPage;

  /// من الأول (بعد الإرسال، أو السحب للتحديث)، ومعها أرقام الرئيسية والخريطة
  Future<void> refresh() async {
    _page = 0;
    _lastPage = 1;
    items.clear();
    await Future.wait([
      loadMore(),
      MyStats.instance.load(),
      MyMap.instance.load(),
    ]);
  }

  /// الصفحة التالية (20 بلاغ)
  Future<void> loadMore() async {
    if (loading || (_page > 0 && !hasMore)) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Api.dio.get(
        '/cases/mine',
        queryParameters: {'page': _page + 1},
      );
      final data = Map<String, dynamic>.from(res.data as Map);
      _page = (data['current_page'] as num?)?.toInt() ?? _page + 1;
      _lastPage = (data['last_page'] as num?)?.toInt() ?? _page;
      total = (data['total'] as num?)?.toInt() ?? total;
      items.addAll((data['data'] as List? ?? const [])
          .map((e) => CaseSummary.fromJson(Map<String, dynamic>.from(e))));
      loaded = true;
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// عند الخروج: لا تبقى بلاغات المستخدم السابق
  void clear() {
    items.clear();
    total = 0;
    _page = 0;
    _lastPage = 1;
    loaded = false;
    error = null;
    MyStats.instance.clear();
    MyMap.instance.clear();
    notifyListeners();
  }
}

/// نقطة في الرسم: بداية اليوم أو الأسبوع، وعدد البلاغات فيه
class StatPoint {
  final DateTime date;
  final int count;

  const StatPoint(this.date, this.count);
}

/// أرقام الرئيسية من GET /cases/mine/stats
class MyStats extends ChangeNotifier {
  MyStats._();
  static final MyStats instance = MyStats._();

  int range = 30; // 7 أو 30 أو 90
  int total = 0;
  int inReview = 0;
  int inExecution = 0;
  int closed = 0;
  Map<String, int> byType = const {};
  String bucket = 'day'; // day أو week
  List<StatPoint> series = const [];

  bool loading = false;
  bool loaded = false;
  Object? error;
  int _ticket = 0; // آخر طلب هو اللي يُعتمد

  double get closureRate => total == 0 ? 0 : closed / total;

  Future<void> load([int? newRange]) async {
    if (newRange != null) range = newRange;
    final ticket = ++_ticket;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Api.dio.get(
        '/cases/mine/stats',
        queryParameters: {'range': range},
      );
      if (ticket != _ticket) return;
      final d = Map<String, dynamic>.from(res.data as Map);
      int n(Object? v) => (v as num?)?.toInt() ?? 0;

      total = n(d['total']);
      inReview = n(d['in_review']);
      inExecution = n(d['in_execution']);
      closed = n(d['closed']);
      byType = Map<String, dynamic>.from(d['by_type'] as Map? ?? const {})
          .map((k, v) => MapEntry(k, n(v)));
      bucket = d['bucket']?.toString() ?? 'day';
      series = (d['series'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .map((e) => StatPoint(DateTime.parse(e['date'].toString()),
          n(e['count'])))
          .toList();
      loaded = true;
    } catch (e) {
      if (ticket == _ticket) error = e;
    } finally {
      if (ticket == _ticket) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    _ticket++;
    total = inReview = inExecution = closed = 0;
    byType = const {};
    series = const [];
    loading = false;
    loaded = false;
    error = null;
    notifyListeners();
  }
}

/// بلاغ على الخريطة: مكانه ومستوى خطورته
class MapCase {
  final int id;
  final String referenceNo;
  final String type;
  final String title;
  final String stage;
  final String? eventDate;
  final double lat;
  final double lng;
  final int riskScore;
  final String riskLevel;

  const MapCase({
    required this.id,
    required this.referenceNo,
    required this.type,
    required this.title,
    required this.stage,
    required this.eventDate,
    required this.lat,
    required this.lng,
    required this.riskScore,
    required this.riskLevel,
  });

  factory MapCase.fromJson(Map<String, dynamic> j) => MapCase(
    id: (j['id'] as num).toInt(),
    referenceNo: j['reference_no']?.toString() ?? '—',
    type: j['type']?.toString() ?? '',
    title: j['title']?.toString() ?? '',
    stage: j['stage']?.toString() ?? '',
    eventDate: j['event_date']?.toString(),
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    riskScore: (j['risk_score'] as num?)?.toInt() ?? 0,
    riskLevel: j['risk_level']?.toString() ?? 'Low',
  );
}

/// بلاغات الخريطة من GET /cases/mine/map
class MyMap extends ChangeNotifier {
  MyMap._();
  static final MyMap instance = MyMap._();

  List<MapCase> items = const [];
  bool loading = false;
  bool loaded = false;
  Object? error;

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Api.dio.get('/cases/mine/map');
      final data = Map<String, dynamic>.from(res.data as Map);
      items = (data['data'] as List? ?? const [])
          .map((e) => MapCase.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      loaded = true;
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void clear() {
    items = const [];
    loading = false;
    loaded = false;
    error = null;
    notifyListeners();
  }
}