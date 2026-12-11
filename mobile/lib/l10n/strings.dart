import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نصوص التطبيق باللغتين. المفاتيح نفسها المستخدمة في ملفات ترجمة الويب.
const Map<String, Map<String, String>> _strings = {
  'ar': {
    'app.name': 'HSEQ',
    'app.tagline': 'السلامة أولًا',

    'login.title': 'تسجيل الدخول',
    'login.welcome': 'مرحبًا بعودتك',
    'login.empno': 'الرقم الوظيفي',
    'login.empno_ph': 'أدخل رقمك الوظيفي',
    'login.password': 'كلمة المرور',
    'login.password_ph': 'أدخل كلمة المرور',
    'login.submit': 'دخول',
    'login.submitting': 'جارٍ الدخول…',
    'login.required': 'هذا الحقل مطلوب',
    'login.error_generic': 'تعذّر الاتصال بالخادم، حاول مرة أخرى',
    'login.not_site_role':
    'هذا التطبيق لأخصائي التقارير ومنسق HSEQ في الحقل فقط. استخدم لوحة الويب.',

    'change.title': 'تغيير كلمة المرور',
    'change.subtitle': 'لأول دخول، عيّن كلمة مرور جديدة قبل المتابعة',
    'change.current': 'كلمة المرور الحالية',
    'change.new': 'كلمة المرور الجديدة',
    'change.confirm': 'تأكيد كلمة المرور',
    'change.policy': '٨ أحرف على الأقل، وتجمع بين حروف وأرقام',
    'change.mismatch': 'كلمتا المرور غير متطابقتين',
    'change.submit': 'تحديث كلمة المرور',
    'change.submitting': 'جارٍ التحديث…',
    'change.done': 'تم تغيير كلمة المرور',
    'change.error': 'تعذّر تحديث كلمة المرور، حاول مرة أخرى',

    'nav.home': 'الرئيسية',
    'nav.list': 'البلاغات',
    'nav.new': 'جديد',
    'nav.notif': 'الإشعارات',
    'nav.reports': 'التقارير',
    'nav.more': 'المزيد',

    'more.language': 'اللغة',
    'more.change_password': 'تغيير كلمة المرور',
    'more.logout': 'تسجيل الخروج',
    'more.logout_confirm': 'هل تريد تسجيل الخروج؟',

    'common.yes': 'نعم',
    'common.cancel': 'إلغاء',
    'common.soon': 'قيد الإنشاء',

    'roles.SiteReportsSpecialist': 'أخصائي التقارير – الموقع',
    'roles.SiteHSEQCoordinator': 'منسق HSEQ – الموقع',
  },
  'en': {
    'app.name': 'HSEQ',
    'app.tagline': 'Safety First',

    'login.title': 'Sign in',
    'login.welcome': 'Welcome back',
    'login.empno': 'Employee number',
    'login.empno_ph': 'Enter your employee number',
    'login.password': 'Password',
    'login.password_ph': 'Enter your password',
    'login.submit': 'Sign in',
    'login.submitting': 'Signing in…',
    'login.required': 'This field is required',
    'login.error_generic': 'Could not reach the server, please try again',
    'login.not_site_role':
    'This app is for site Reports Specialists and HSEQ Coordinators only. Use the web dashboard.',

    'change.title': 'Change password',
    'change.subtitle': 'On first sign-in, set a new password before continuing',
    'change.current': 'Current password',
    'change.new': 'New password',
    'change.confirm': 'Confirm password',
    'change.policy': 'At least 8 characters, with letters and numbers',
    'change.mismatch': 'Passwords do not match',
    'change.submit': 'Update password',
    'change.submitting': 'Updating…',
    'change.done': 'Password changed',
    'change.error': 'Could not update password, please try again',

    'nav.home': 'Home',
    'nav.list': 'Reports',
    'nav.new': 'New',
    'nav.notif': 'Notifications',
    'nav.reports': 'Periodic',
    'nav.more': 'More',

    'more.language': 'Language',
    'more.change_password': 'Change password',
    'more.logout': 'Sign out',
    'more.logout_confirm': 'Do you want to sign out?',

    'common.yes': 'Yes',
    'common.cancel': 'Cancel',
    'common.soon': 'Under construction',

    'roles.SiteReportsSpecialist': 'Reports Specialist – Site',
    'roles.SiteHSEQCoordinator': 'HSEQ Coordinator – Site',
  },
};

/// اللغة الحالية، تُحفظ في الهاتف
class AppLang extends ChangeNotifier {
  AppLang._();
  static final AppLang instance = AppLang._();

  static const _prefKey = 'hseq_lang';
  String _code = 'ar';

  String get code => _code;
  Locale get locale => Locale(_code);
  bool get isArabic => _code == 'ar';

  /// تُستدعى مرة عند فتح التطبيق
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _code = prefs.getString(_prefKey) ?? 'ar';
  }

  Future<void> set(String code) async {
    if (code == _code) return;
    _code = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, code);
    notifyListeners();
  }
}

/// ترجمة مفتاح: tr('login.submit')
String tr(String key) => _strings[AppLang.instance.code]?[key] ?? key;