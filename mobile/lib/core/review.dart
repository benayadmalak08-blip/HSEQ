import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

/// عنصر بانتظار مراجعة منسق HSEQ – الحقل (GET /review/pending)
class PendingItem {
  final String type; // case / weekly_report / monthly_report
  final int id;
  final String referenceNo;
  final String title;
  final String? caseType; // UA / UC / NM / INC (للبلاغ فقط)
  final String? riskLevel; // Low / Medium / High (للبلاغ فقط)
  final DateTime? arrivedAt; // وقت وصوله للمنسق
  final bool isLate; // التقرير فات موعده (FR-131)
  final String? returnReason; // أرجعته الإدارة للمنسق بهذا السبب (UC-12)

  bool get fromHq => (returnReason ?? '').trim().isNotEmpty;

  const PendingItem({
    required this.type,
    required this.id,
    required this.referenceNo,
    required this.title,
    this.caseType,
    this.riskLevel,
    this.arrivedAt,
    required this.isLate,
    this.returnReason,
  });

  factory PendingItem.fromJson(Map<String, dynamic> j) => PendingItem(
        type: j['type']?.toString() ?? 'case',
        id: (j['id'] as num).toInt(),
        referenceNo: j['reference_no']?.toString() ?? '—',
        title: j['title']?.toString() ?? '',
        caseType: j['case_type_code']?.toString(),
        riskLevel: j['risk_level']?.toString(),
        arrivedAt: DateTime.tryParse('${j['arrived_at']}'),
        isLate: j['is_late'] == true || j['is_late'] == 1,
        returnReason: j['return_reason']?.toString(),
      );
}

/// «بانتظار مراجعتي»: بلاغات وتقارير الحقل في مرحلة مراجعة المنسق
class ReviewInbox extends ChangeNotifier {
  ReviewInbox._();
  static final instance = ReviewInbox._();

  List<PendingItem> items = [];
  bool loaded = false;

  /// وصل من الأخصائي (ما ينتظر مراجعته)
  List<PendingItem> get fromSite => items.where((i) => !i.fromHq).toList();

  /// أرجعته الإدارة إليه (المُرجَع من الإدارة)
  List<PendingItem> get fromHq => items.where((i) => i.fromHq).toList();

  bool loading = false;
  Object? error;

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Api.dio.get('/review/pending');
      final list = (res.data['items'] as List? ?? const []);
      items = list
          .map((e) => PendingItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      loaded = true;
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// عند تسجيل الخروج
  void clear() {
    items = [];
    loaded = false;
    error = null;
    notifyListeners();
  }
}

/// قرار المنسق على عنصر في مرحلته (UC-09، UC-12)
class ReviewActions {
  ReviewActions._();

  /// UC-09: الإرسال إلى الإدارة. يرمي LateReasonNeeded إذا التقرير متأخر وما فيه سبب
  static Future<void> forward(String type, int id, {String? lateReason}) async {
    try {
      await Api.dio.post('/review/$type/$id/forward', data: {
        if (lateReason != null && lateReason.trim().isNotEmpty)
          'late_reason': lateReason.trim(),
      });
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 422 &&
          data is Map &&
          data['errors'] is Map &&
          (data['errors'] as Map).containsKey('late_reason')) {
        throw const LateReasonNeeded();
      }
      rethrow;
    }
  }

  /// UC-12: الإرجاع إلى أخصائي التقارير – الحقل بسبب مكتوب
  static Future<void> sendBack(String type, int id, String reason) =>
      Api.dio.post('/review/$type/$id/return', data: {'reason': reason.trim()});
}

/// التقرير فات موعده: يلزم سبب التأخير قبل الإرسال (UC-09 مسار 3أ)
class LateReasonNeeded implements Exception {
  const LateReasonNeeded();
}