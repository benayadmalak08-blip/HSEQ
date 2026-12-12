import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نصوص التطبيق باللغتين. المفاتيح نفسها المستخدمة في ملفات ترجمة الويب.
const Map<String, Map<String, String>> _strings = {
  'ar': {
    'app.name': 'HSEQ',
    'app.tagline': 'السلامة أولًا',

    'pillar.safety': 'السلامة',
    'pillar.health': 'الصحة',
    'pillar.environment': 'البيئة',
    'pillar.quality': 'الجودة',

    'login.title': 'تسجيل الدخول',
    'login.welcome': 'مرحبًا بعودتك',
    'login.subtitle': 'سجّل دخولك لمتابعة بلاغات وتقارير الحقل',
    'login.empno': 'الرقم الوظيفي',
    'login.empno_ph': 'أدخل رقمك الوظيفي',
    'login.password': 'كلمة المرور',
    'login.password_ph': 'أدخل كلمة المرور',
    'login.submit': 'دخول',
    'login.submitting': 'جارٍ الدخول…',
    'login.required': 'هذا الحقل مطلوب',
    'login.forgot': 'نسيت كلمة المرور؟',
    'login.accounts_note': 'الحسابات يصدرها مدير النظام فقط',
    'login.error_generic': 'تعذّر الاتصال بالخادم، حاول مرة أخرى',
    'login.not_site_role':
    'هذا التطبيق لأخصائي التقارير ومنسق HSEQ في الحقل فقط. استخدم لوحة الويب.',

    'change.title': 'تغيير كلمة المرور',
    'change.subtitle': 'لأول دخول، عيّن كلمة مرور جديدة قبل المتابعة',
    'change.first_time': 'أول دخول؟ عيّن كلمة مرور جديدة',
    'change.keep_safe': 'حافظ على أمان حسابك',
    'change.card_title': 'كلمة مرور جديدة',
    'change.current': 'كلمة المرور الحالية',
    'change.new': 'كلمة المرور الجديدة',
    'change.confirm': 'تأكيد كلمة المرور',
    'change.rule_len': '٨ أحرف على الأقل',
    'change.rule_mix': 'تجمع بين حروف وأرقام',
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

    'home.morning': 'صباح الخير',
    'home.evening': 'مساء الخير',
    'home.my_site': 'حقلك',
    'home.drafts': 'مسودات',
    'home.sent': 'مُرسلة',
    'home.returned': 'مُرجعة',
    'home.new_report': 'بلاغ جديد',
    'home.quick': 'وصول سريع',
    'home.to_review': 'للمراجعة',
    'home.audits': 'التدقيق',
    'home.recent': 'آخر البلاغات',
    'home.no_reports': 'لا توجد بلاغات بعد',
    'home.no_reports_hint': 'اختر نوع البلاغ من الأعلى لتسجيل أول بلاغ',
    'home.no_review_hint': 'البلاغات المرسلة من الأخصائي تظهر هنا للمراجعة',

    // أنواع البلاغ (نفس جدول case_types في الخادم)
    'type.UA': 'سلوك غير آمن',
    'type.UC': 'وضع غير آمن',
    'type.NM': 'حادث وشيك',
    'type.INC': 'حادث / إصابة',

    'more.settings': 'الإعدادات',
    'more.language': 'اللغة',
    'more.change_password': 'تغيير كلمة المرور',
    'more.appearance': 'المظهر',
    'more.light': 'فاتح',
    'more.dark': 'داكن',
    'more.system': 'حسب إعدادات الهاتف',
    'more.system_hint': 'يتبع الوضع الفاتح أو الداكن في الهاتف',
    'more.active': 'نشط',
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

    'pillar.safety': 'Safety',
    'pillar.health': 'Health',
    'pillar.environment': 'Environment',
    'pillar.quality': 'Quality',

    'login.title': 'Sign in',
    'login.welcome': 'Welcome back',
    'login.subtitle': 'Sign in to follow up on site reports',
    'login.empno': 'Employee number',
    'login.empno_ph': 'Enter your employee number',
    'login.password': 'Password',
    'login.password_ph': 'Enter your password',
    'login.submit': 'Sign in',
    'login.submitting': 'Signing in…',
    'login.required': 'This field is required',
    'login.forgot': 'Forgot password?',
    'login.accounts_note': 'Accounts are issued by the system admin only',
    'login.error_generic': 'Could not reach the server, please try again',
    'login.not_site_role':
    'This app is for site Reports Specialists and HSEQ Coordinators only. Use the web dashboard.',

    'change.title': 'Change password',
    'change.subtitle': 'On first sign-in, set a new password before continuing',
    'change.first_time': 'First sign-in? Set a new password',
    'change.keep_safe': 'Keep your account safe',
    'change.card_title': 'New password',
    'change.current': 'Current password',
    'change.new': 'New password',
    'change.confirm': 'Confirm password',
    'change.rule_len': 'At least 8 characters',
    'change.rule_mix': 'Mix of letters and numbers',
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

    'home.morning': 'Good morning',
    'home.evening': 'Good evening',
    'home.my_site': 'Your site',
    'home.drafts': 'Drafts',
    'home.sent': 'Sent',
    'home.returned': 'Returned',
    'home.new_report': 'New report',
    'home.quick': 'Quick access',
    'home.to_review': 'To review',
    'home.audits': 'Audits',
    'home.recent': 'Recent reports',
    'home.no_reports': 'No reports yet',
    'home.no_reports_hint': 'Pick a report type above to log your first report',
    'home.no_review_hint': 'Reports sent by the specialist appear here for review',

    'type.UA': 'Unsafe act',
    'type.UC': 'Unsafe condition',
    'type.NM': 'Near miss',
    'type.INC': 'Incident / injury',

    'more.settings': 'Settings',
    'more.language': 'Language',
    'more.change_password': 'Change password',
    'more.appearance': 'Appearance',
    'more.light': 'Light',
    'more.dark': 'Dark',
    'more.system': 'Use device settings',
    'more.system_hint': 'Follows your phone\'s light or dark mode',
    'more.active': 'Active',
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