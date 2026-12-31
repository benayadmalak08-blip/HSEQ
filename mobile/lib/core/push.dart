import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../screens/more/notif_open.dart';
import 'api.dart';
import 'auth.dart';
import 'notifications.dart';
import 'ui.dart';

/// إشعارات الهاتف (Firebase):
/// بعد الدخول يُسجَّل رمز الجهاز في الخادم، وعند الخروج يُلغى.
class Push {
  Push._();
  static final Push instance = Push._();

  /// لعرض الإشعار كشريط إذا وصل والتطبيق مفتوح
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// لفتح العنصر من الشريط أو من إشعار النظام
  static final navigatorKey = GlobalKey<NavigatorState>();

  int? _userId; // آخر مستخدم سجّلنا جهازه
  bool _started = false;

  /// تُستدعى مرة واحدة بعد استعادة الجلسة في main.dart
  void start() {
    if (_started) return;
    _started = true;

    final m = FirebaseMessaging.instance;

    // Firebase بدّل الرمز: نرسل الجديد إن كان المستخدم داخلًا
    m.onTokenRefresh.listen((t) {
      if (Auth.instance.loggedIn) _send(t);
    });

    // إشعار وصل والتطبيق مفتوح: شريط فوق الشاشة يقعد لين المستخدم يضغط عليه (FR-84)
    FirebaseMessaging.onMessage.listen((msg) {
      // إشعار جديد: الجرس يتحدث، والقائمة لو مفتوحة
      Notifications.instance.loaded
          ? Notifications.instance.refresh()
          : Notifications.instance.loadCount();
      final n = msg.notification;
      if (n == null) return;
      final text = [n.title, n.body]
          .where((s) => s != null && s.isNotEmpty)
          .join(' — ');
      _banner(text, msg);
    });

    // ضغط على إشعار النظام والتطبيق في الخلفية: يفتح العنصر
    FirebaseMessaging.onMessageOpenedApp.listen(_openFrom);
    // التطبيق كان مسكّر وتفتح من الإشعار: نستنوا شاشة البداية والدخول، وبعدها نفتحوا العنصر
    m.getInitialMessage().then((msg) {
      if (msg == null) return;
      Future.delayed(const Duration(seconds: 6), () {
        if (Auth.instance.loggedIn) _openFrom(msg);
      });
    });

    // نتابع الدخول والخروج
    Auth.instance.addListener(_onAuth);
    _onAuth(); // الجلسة المستعادة عند فتح التطبيق
  }

  /// الشريط: الإشعار الجديد ياخذ مكان القديم، ويختفي بس لما يضغط عليه
  void _banner(String text, RemoteMessage msg) {
    final m = messengerKey.currentState;
    if (m == null) return;
    void tap() {
      m.hideCurrentMaterialBanner();
      _openFrom(msg);
    }

    m
      ..hideCurrentMaterialBanner()
      ..showMaterialBanner(MaterialBanner(
        backgroundColor: Theme.of(m.context).colorScheme.surface,
        elevation: 4,
        leading: const Icon(Icons.notifications_active_rounded, color: kBronze),
        content: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
        ),
        actions: [
          TextButton(
            onPressed: tap,
            child: Text(tr('notif.open_item'),
                style: const TextStyle(color: kBronze, fontWeight: FontWeight.w700)),
          ),
        ],
      ));
  }

  /// يفتح العنصر من بيانات الإشعار: case_id للبلاغ، أو subject_type + subject_id للباقي
  Future<void> _openFrom(RemoteMessage msg) async {
    final d = msg.data;
    final caseId = int.tryParse('${d['case_id'] ?? ''}');
    final type = caseId != null ? 'case' : d['subject_type']?.toString();
    final id = caseId ?? int.tryParse('${d['subject_id'] ?? ''}');
    final nav = navigatorKey.currentState;
    if (type == null || id == null || nav == null) return;
    // رقم البلاغ من نص الإشعار (مثل A100-UC-0001) لعنوان الصفحة
    final ref = RegExp(r'[A-Z0-9]+-[A-Z0-9]+-\d+')
        .firstMatch('${msg.notification?.body ?? ''}')
        ?.group(0);
    try {
      final page = await notifPage(type, id, ref);
      if (page == null) return;
      await nav.push(MaterialPageRoute(builder: (_) => page));
      Notifications.instance.loaded
          ? Notifications.instance.refresh()
          : Notifications.instance.loadCount();
    } catch (e) {
      messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(Api.serverMessage(e) ?? tr('notif.open_failed'))));
    }
  }

  void _onAuth() {
    final id = Auth.instance.user?.id;
    if (id == _userId) return;
    final wasLoggedIn = _userId != null;
    _userId = id;

    if (id != null) {
      _register();
    } else if (wasLoggedIn) {
      // خرج: الخادم مسح الرمز، ونلغيه من Firebase أيضًا
      FirebaseMessaging.instance.deleteToken().catchError((_) {});
    }
  }

  Future<void> _register() async {
    try {
      final m = FirebaseMessaging.instance;
      // أندرويد 13 فما فوق: يظهر طلب الإذن مرة واحدة
      final s = await m.requestPermission();
      if (s.authorizationStatus == AuthorizationStatus.denied) return;

      final token = await m.getToken();
      if (token != null) await _send(token);
    } catch (e) {
      debugPrint('[PUSH] $e');
    }
  }

  Future<void> _send(String token) async {
    try {
      await Api.dio.post('/device-token', data: {'token': token});
    } catch (e) {
      // لا نزعج المستخدم: نحاول مرة أخرى عند الدخول القادم
      debugPrint('[PUSH] $e');
    }
  }
}