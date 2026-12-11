/// إعدادات الاتصال بالخادم
class AppConfig {
  /// عنوان الـ API.
  /// المحاكي: 10.0.2.2 يعني جهازك.
  /// الهاتف الحقيقي: يتبدّل برقم IPv4 متاع جهازك من ipconfig.
  static const String apiBaseUrl = 'http://10.0.2.2:8000/api';

  /// أقصى وقت لانتظار رد الخادم
  static const Duration timeout = Duration(seconds: 20);
}