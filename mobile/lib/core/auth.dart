import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'my_cases.dart';
import 'notifications.dart';
import 'field_actions.dart';
import 'review.dart';
import 'quality.dart';

/// الأدوار المسموح لها بالتطبيق
const Set<String> kSiteRoles = {'SiteReportsSpecialist', 'SiteHSEQCoordinator'};

class AppUser {
  final int id;
  final String employeeNo;
  final String name;
  final String role;
  final String? siteCode; // فارغ = الإدارة الرئيسية
  final String? email;

  const AppUser({
    required this.id,
    required this.employeeNo,
    required this.name,
    required this.role,
    this.siteCode,
    this.email,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
    id: j['id'] as int,
    employeeNo: j['employee_no'].toString(),
    name: j['name'] as String,
    role: j['role'] as String,
    siteCode: j['site_code'] as String?,
    email: j['email'] as String?,
  );

  bool get isSpecialist => role == 'SiteReportsSpecialist';
}



/// خطأ: دور من أدوار الإدارة حاول الدخول من التطبيق
class NotSiteRoleException implements Exception {}

class Auth extends ChangeNotifier {
  Auth._();
  static final Auth instance = Auth._();

  static const _storage = FlutterSecureStorage();
  static const _mustChangeKey = 'hseq_must_change';

  AppUser? user;
  bool mustChangePassword = false;

  bool get loggedIn => user != null;

  /// عند فتح التطبيق: إن وُجد رمز محفوظ نستعيد المستخدم
  Future<void> restore() async {
    final token = await Api.readToken();
    if (token == null) return;
    try {
      final res = await Api.dio.get('/me');
      final u = AppUser.fromJson(res.data['user']);
      if (!kSiteRoles.contains(u.role)) {
        await _clearLocal();
        return;
      }
      user = u;
      mustChangePassword = await _storage.read(key: _mustChangeKey) == '1';
    } catch (e) {
      // رمز ملغي أو منتهي: نمسحه. خطأ شبكة: نبقى على شاشة الدخول.
      if (Api.statusCode(e) == 401) await _clearLocal();
    }
  }

  /// FR-01 – FR-04
  Future<void> login(String employeeNo, String password) async {
    final res = await Api.dio.post('/login', data: {
      'employee_no': employeeNo.trim(),
      'password': password,
      'device': 'android',
    });

    final token = res.data['token'] as String;
    final u = AppUser.fromJson(res.data['user']);

    // أدوار الإدارة: نلغي الرمز في الخادم ونرفض
    if (!kSiteRoles.contains(u.role)) {
      try {
        await Api.dio.post(
          '/logout',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      } catch (_) {}
      throw NotSiteRoleException();
    }

    await Api.saveToken(token);
    mustChangePassword = res.data['must_change_password'] == true;
    await _storage.write(
      key: _mustChangeKey,
      value: mustChangePassword ? '1' : '0',
    );
    user = u;
    notifyListeners();
  }

  /// FR-05 – FR-08
  Future<void> changePassword(
      String current,
      String newPassword,
      String confirm,
      ) async {
    await Api.dio.post('/change-password', data: {
      'current_password': current,
      'new_password': newPassword,
      'new_password_confirmation': confirm,
    });
    mustChangePassword = false;
    await _storage.write(key: _mustChangeKey, value: '0');
    notifyListeners();
  }
  /// بعد تغيير البريد من الإعدادات: نحدّث البريد المعروض بدون إعادة دخول
  void setEmail(String email) {
    final u = user;
    if (u == null) return;
    user = AppUser(
      id: u.id,
      employeeNo: u.employeeNo,
      name: u.name,
      role: u.role,
      siteCode: u.siteCode,
      email: email,
    );
    notifyListeners();
  }
  /// FR-10
  Future<void> logout() async {
    try {
      await Api.dio.post('/logout');
    } catch (_) {
      // حتى لو الخادم غير متاح، نخرج من الهاتف
    }
    await _clearLocal();
    notifyListeners();
  }

  Future<void> _clearLocal() async {
    await Api.clearToken();
    await _storage.delete(key: _mustChangeKey);
    user = null;
    mustChangePassword = false;
    // لا تبقى بلاغات المستخدم السابق على الهاتف
    MyCases.instance.clear();
    Notifications.instance.clear();
    ReviewInbox.instance.clear();
    LateActions.instance.clear();
    QualityStore.instance.clear();
  }
}