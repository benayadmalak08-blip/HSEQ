import 'package:flutter/foundation.dart';

import 'api.dart';

/// إشعار واحد من GET /notifications (FR-82)
class AppNotification {
  final int id;
  final String category; // Urgent / Returned / New
  final String text;
  bool isRead;
  final DateTime? createdAt;
  final String? subjectType; // case / weekly_report / monthly_report
  final int? subjectId;
  final String? referenceNo; // للبلاغات فقط

  AppNotification({
    required this.id,
    required this.category,
    required this.text,
    required this.isRead,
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
  int unread = 0;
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
      unread = (d['unread'] as num?)?.toInt() ?? unread;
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
      unread = ((res.data as Map)['unread'] as num?)?.toInt() ?? 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markRead(AppNotification n) async {
    if (n.isRead) return;
    n.isRead = true;
    if (unread > 0) unread--;
    notifyListeners();
    try {
      final res = await Api.dio.post('/notifications/${n.id}/read');
      unread = ((res.data as Map)['unread'] as num?)?.toInt() ?? unread;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    for (final n in items) {
      n.isRead = true;
    }
    unread = 0;
    notifyListeners();
    try {
      await Api.dio.post('/notifications/read-all');
    } catch (_) {}
  }

  /// عند الخروج
  void clear() {
    items.clear();
    unread = 0;
    _next = 1;
    loaded = false;
    error = null;
    notifyListeners();
  }
}