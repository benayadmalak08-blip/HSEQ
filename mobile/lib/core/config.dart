import 'package:flutter/foundation.dart' show kIsWeb;

/// إعدادات الاتصال بالخادم
class AppConfig {
  /// رقم IPv4 متاع جهازك من ipconfig (للهاتف الحقيقي).
  /// يتبدّل لو تبدّلت الشبكة.
  static const String pcIp = '10.0.2.2';

  /// المتصفح على نفس الجهاز: 127.0.0.1. الهاتف: رقم الجهاز في الشبكة.
  static String get apiBaseUrl => kIsWeb
      ? 'http://127.0.0.1:8000/api'
      : 'http://$pcIp:8000/api';

  /// أقصى وقت لانتظار رد الخادم
  static const Duration timeout = Duration(seconds: 20);
}