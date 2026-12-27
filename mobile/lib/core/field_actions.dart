import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

/// إجراء في بلاغ معتمد من الحقل (GET /actions)
class FieldAction {
  final int id;
  final int caseId;
  final String referenceNo;
  final String caseType;
  final String caseStage;
  final String description;
  final String type; // Corrective / Preventive
  final String department;
  final String dueDate; // YYYY-MM-DD
  final String status; // NotSubmitted / AwaitingManagerClose / ReturnedToSpecialist / Closed
  final String? returnReason; // سبب إرجاع المدير
  final String? managerMessage; // رسالة الأخصائي
  final bool isLate;
  final bool canConfirm;

  const FieldAction({
    required this.id,
    required this.caseId,
    required this.referenceNo,
    required this.caseType,
    required this.caseStage,
    required this.description,
    required this.type,
    required this.department,
    required this.dueDate,
    required this.status,
    this.returnReason,
    this.managerMessage,
    required this.isLate,
    required this.canConfirm,
  });

  factory FieldAction.fromJson(Map<String, dynamic> j) {
    bool b(Object? v) => v == true || v == 1 || v == '1';
    String? s(Object? v) {
      final t = v?.toString().trim();
      return t == null || t.isEmpty ? null : t;
    }

    return FieldAction(
      id: (j['id'] as num).toInt(),
      caseId: (j['case_id'] as num).toInt(),
      referenceNo: j['reference_no']?.toString() ?? '—',
      caseType: j['case_type_code']?.toString() ?? '',
      caseStage: j['case_stage']?.toString() ?? '',
      description: j['description']?.toString() ?? '',
      type: j['type']?.toString() ?? 'Corrective',
      department: j['department']?.toString() ?? '—',
      dueDate: j['due_date']?.toString() ?? '',
      status: j['closure_stage']?.toString() ?? 'NotSubmitted',
      returnReason: s(j['return_reason']),
      managerMessage: s(j['manager_message']),
      isLate: b(j['is_late']),
      canConfirm: b(j['can_confirm']),
    );
  }
}

/// إجراءات الحقل (UC-49) وتأكيد التنفيذ (UC-14)
class FieldActions {
  FieldActions._();

  /// القائمة + عدد كل حالة + عدد المتأخر
  static Future<(List<FieldAction>, Map<String, int>, int)> list({
    String? status,
    bool late = false,
  }) async {
    final res = await Api.dio.get('/actions', queryParameters: {
      if (status != null) 'status': status,
      if (late) 'late': 1,
    });
    final d = Map<String, dynamic>.from(res.data as Map);
    final items = (d['items'] as List? ?? const [])
        .map((e) => FieldAction.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final counts = d['counts'] is Map
        ? Map<String, dynamic>.from(d['counts'] as Map)
        .map((k, v) => MapEntry(k, int.tryParse('$v') ?? 0))
        : <String, int>{};
    return (items, counts, int.tryParse('${d['late']}') ?? 0);
  }

  /// تأكيد التنفيذ: رسالة + صورة إثبات (إجبارية) + سبب التأخير لو متأخر
  static Future<void> confirm({
    required int id,
    required String message,
    required String photoPath,
    String? lateReason,
  }) async {
    final form = FormData.fromMap({
      'message': message,
      'photo': await MultipartFile.fromFile(
        photoPath,
        filename: photoPath.split('/').last,
      ),
      if (lateReason != null && lateReason.trim().isNotEmpty)
        'late_reason': lateReason.trim(),
    });
    await Api.dio.post('/actions/$id/confirm', data: form);
  }
}

/// الإجراءات المتأخرة في الحقل (رئيسية المنسق)
class LateActions extends ChangeNotifier {
  LateActions._();
  static final instance = LateActions._();

  List<FieldAction> items = [];
  bool loaded = false;
  bool loading = false;
  Object? error;

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final (list, _, _) = await FieldActions.list(late: true);
      items = list;
      loaded = true;
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void clear() {
    items = [];
    loaded = false;
    error = null;
    notifyListeners();
  }
}