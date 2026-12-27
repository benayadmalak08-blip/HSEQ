import 'package:flutter/foundation.dart';

import 'api.dart';

/// إشعار واحد من GET /notifications (FR-82)
class AppNotification {
  final int id;
  final String category; // Urgent / Returned / New
  final String text;
  bool isRead;
  final bool needsAction; // يطلب تصرّفًا من المستلم
  bool isDone; // انتهى المطلوب منه (تصرّف فيه، أو قُرئ إن كان للاطلاع)
  final DateTime? createdAt;
  final String? subjectType; // case / weekly_report / monthly_report
  final int? subjectId;
  final String? referenceNo; // للبلاغات فقط

  AppNotification({
    required this.id,
    required this.category,
    required this.text,
    required this.isRead,
    required this.needsAction,
    required this.isDone,
    this.createdAt,
    this.subjectType,
    this.subjectId,
    this.referenceNo,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: (j['id'] as num).toInt(),
    category: j['category']?.toString() ?? 'New',
    text: j['text']?.toString() ?? '',
    isRead: j['is_read'] == true || j['is_read'] == 1,
    needsAction: j['needs_action'] == true || j['needs_action'] == 1,
    isDone: j['is_done'] == true || j['is_done'] == 1,
    createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
    subjectType: j['subject_type']?.toString(),
    subjectId: (j['subject_id'] as num?)?.toInt(),
    referenceNo: j['reference_no']?.toString(),
  );
}

/// إشعارات المستخدم: الجرس وشاشة الإشعارات يستمعوا لها
class Notifications extends ChangeNotifier {
  Notifications._();
  static final Notifications instance = Notifications._();

  final List<AppNotification> items = [];

  /// رقم الجرس: ما يحتاج تصرفك أو لم تقرأه بعد (pending من الخادم)
  int unread = 0;

  /// عدد ما تم
  int done = 0;
  int? _next = 1; // الصفحة الجاية (null = خلصت)
  bool loading = false;
  bool loaded = false;
  Object? error;

  bool get hasMore => _next != null;

  Future<void> refresh() async {
    _next = 1;
    items.clear();
    await loadMore();
  }

  Future<void> loadMore() async {
    if (loading || _next == null) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Api.dio
          .get('/notifications', queryParameters: {'page': _next});
      final d = Map<String, dynamic>.from(res.data as Map);
      _counts(d);
      items.addAll((d['items'] as List? ?? const []).map(
              (e) => AppNotification.fromJson(Map<String, dynamic>.from(e))));
      _next = (d['next_page'] as num?)?.toInt();
      loaded = true;
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// العدد فقط (للجرس)
  Future<void> loadCount() async {
    try {
      final res = await Api.dio.get('/notifications/unread-count');
      _counts(Map<String, dynamic>.from(res.data as Map));
      notifyListeners();
    } catch (_) {}
  }

  /// pending = رقم الجرس (القديم: unread)
  void _counts(Map<String, dynamic> d) {
    unread = (d['pending'] as num? ?? d['unread'] as num?)?.toInt() ?? unread;
    done = (d['done'] as num?)?.toInt() ?? done;
  }

  Future<void> markRead(AppNotification n) async {
    if (n.isRead) return;
    n.isRead = true;
    if (!n.needsAction) n.isDone = true; // للاطلاع: يتم بالقراءة
    notifyListeners();
    try {
      final res = await Api.dio.post('/notifications/${n.id}/read');
      _counts(Map<String, dynamic>.from(res.data as Map));
      notifyListeners();
    } catch (_) {}
  }

  /// UC-28 خطوة 3: عند فتح الشاشة تُعلَّم المعروضة مقروءة في الخادم، ويتحدّث الجرس.
  /// تبقى مميّزة على الشاشة خلال هذه الزيارة حتى يعرف المستخدم الجديد منها.
  Future<void> markSeen() async {
    try {
      final res = await Api.dio.post('/notifications/read-all');
      _counts(Map<String, dynamic>.from(res.data as Map));
      notifyListeners();
    } catch (_) {}
  }

  /// عند الخروج
  void clear() {
    items.clear();
    unread = 0;
    done = 0;
    _next = 1;
    loaded = false;
    error = null;
    notifyListeners();
  }
}