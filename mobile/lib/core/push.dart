import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'auth.dart';
import 'notifications.dart';

/// إشعارات الهاتف (Firebase):
/// بعد الدخول يُسجَّل رمز الجهاز في الخادم، وعند الخروج يُلغى.
class Push {
  Push._();
  static final Push instance = Push._();

  /// لعرض الإشعار كشريط صغير إذا وصل والتطبيق مفتوح
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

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

    // إشعار وصل والتطبيق مفتوح: شريط صغير أسفل الشاشة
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
      messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 5)),
      );
    });

    // نتابع الدخول والخروج
    Auth.instance.addListener(_onAuth);
    _onAuth(); // الجلسة المستعادة عند فتح التطبيق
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