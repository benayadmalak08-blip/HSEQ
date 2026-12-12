import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../l10n/strings.dart';
import 'config.dart';

/// الاتصال بخادم Laravel (مثل services/api.js في الويب)
class Api {
  Api._();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'hseq_token';

  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.timeout,
      receiveTimeout: AppConfig.timeout,
      headers: {'Accept': 'application/json'},
    ),
  )
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // إرفاق رمز الدخول تلقائيًا مع كل طلب
          final token = await _storage.read(key: _tokenKey);
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          // لغة رسائل الخادم = لغة التطبيق الحالية
          options.headers['X-Lang'] = AppLang.instance.code;
          handler.next(options);
        },
      ),
    )
  // وضع التجربة فقط: يطبع كل طلب ورده أو خطأه في الطرفية
    ..interceptors.addAll([
      if (kDebugMode)
        LogInterceptor(
          requestHeader: false,
          responseHeader: false,
          requestBody: false,
          responseBody: true,
          error: true,
          logPrint: (o) => debugPrint('[API] $o'),
        ),
    ]);

  // ---- رمز الدخول (محفوظ مشفّرًا في الهاتف) ----
  static Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<String?> readToken() => _storage.read(key: _tokenKey);

  static Future<void> clearToken() => _storage.delete(key: _tokenKey);

  // ---- الأخطاء ----

  /// هل الخطأ سببه عدم الوصول للخادم (لا شبكة، أو الخادم مطفأ)؟
  static bool isNetworkError(Object e) {
    if (e is! DioException) return false;
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout;
  }

  /// رسالة الخطأ القادمة من Laravel، أو null إن لم توجد
  static String? serverMessage(Object e) {
    if (e is! DioException) return null;
    final data = e.response?.data;
    if (data is! Map) return null;

    // أخطاء التحقق (422): أول رسالة
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
    }

    final message = data['message'];
    return message is String ? message : null;
  }

  /// رمز حالة HTTP (401، 403، 423...)
  static int? statusCode(Object e) =>
      e is DioException ? e.response?.statusCode : null;
}