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
    'home.view_all': 'عرض الكل',
    'home.no_reports': 'لا توجد بلاغات بعد',
    'home.no_reports_hint': 'اضغط + في الأسفل لتسجيل أول بلاغ',
    'home.no_review_hint': 'البلاغات المرسلة من الأخصائي تظهر هنا للمراجعة',

    // لوحة الرئيسية (إحصائيات بلاغاتي)
    'home.total': 'إجمالي البلاغات',
    'home.in_review': 'قيد المراجعة',
    'home.in_exec': 'قيد التنفيذ',
    'home.closed': 'مغلقة',
    'home.stats': 'البلاغات حسب تاريخ الحدث',
    'home.r7': '7 أيام',
    'home.r30': '30 يومًا',
    'home.r90': '90 يومًا',
    'home.reports_unit': 'بلاغ',
    'home.by_type': 'حسب النوع',
    'home.status': 'حالة البلاغات',
    'home.closure_rate': 'نسبة الإغلاق',
    'home.my_reports': 'بلاغاتي',
    'home.of_100': 'من 100',
    'home.closed_of': '{c} من {t} بلاغ مغلقة',
    'home.peak': 'الأعلى: {n} بلاغ في {d}',
    'home.no_activity': 'لا توجد بلاغات في هذه الفترة',

    // أنواع البلاغ (نفس جدول case_types في الخادم)
    'type.UA': 'سلوك غير آمن',
    'type.UC': 'وضع غير آمن',
    'type.NM': 'حادث وشيك',
    'type.INC': 'حادث / إصابة',

    // نموذج البلاغ (الميزة 2): نفس أعمدة سجل الشركة
    'report.new': 'بلاغ جديد',
    'report.pick_type': 'اختر نوع البلاغ',
    'report.load_failed':
    'تعذّر تحميل قوائم النموذج. تحقّق من الاتصال وحاول مرة أخرى.',
    'report.offline_lists':
    'لا يوجد اتصال: تُستخدم القوائم المحفوظة على الجهاز',
    'report.sec_event': 'الحدث',
    'report.sec_details': 'التفاصيل',
    'report.sec_classify': 'التصنيف',
    'report.sec_risk': 'تقييم الخطورة',
    'report.sec_actions': 'الإجراءات المقترحة',
    'report.domain': 'المجال',
    'report.date': 'التاريخ',
    'report.time': 'الوقت',
    'report.event_site': 'موقع الحدث',
    'report.location': 'المكان',
    'report.equipment': 'المعدة المعنية',
    'report.contractor': 'اسم المقاول',
    'report.activity': 'النشاط',
    'report.event_dept': 'قسم الحدث (DEPT)',
    'report.title': 'الوصف المختصر',
    'report.description': 'وصف إضافي (اختياري)',
    'report.potential': 'النتائج المحتملة',
    'report.immediate': 'الإجراء الفوري (اختياري)',
    'report.golden_rule': 'القاعدة الذهبية (اختياري)',
    'report.golden_none': 'بدون قاعدة ذهبية',
    'report.department': 'الجهة المعنية',
    'report.none': 'لا يوجد',
    'report.choose': 'اختر',
    'report.future': 'لا يمكن أن يكون وقت الحدث في المستقبل',
    'report.risk_pick':
    'اختر الخانة التي تجمع الاحتمالية والشدة المناسبتين',
    'report.risk_required': 'اختر مستوى الخطورة من المصفوفة',
    'report.matrix_axes': 'الصفوف: الشدة · الأعمدة: الاحتمالية',
    'report.likelihood': 'الاحتمالية',
    'report.severity': 'الشدة',
    'report.risk_level': 'مستوى الخطورة',
    'report.actions_hint':
    'اختياري: إجراء تصحيحي أو وقائي، بالجهة المسؤولة وموعد التنفيذ',
    'report.add_action': 'إضافة إجراء',
    'report.action_desc': 'وصف الإجراء',
    'report.action_type': 'نوع الإجراء',
    'report.action_dept': 'الجهة المسؤولة عن التنفيذ',
    'report.action_due': 'موعد التنفيذ',
    'report.save_draft': 'حفظ مسودة',
    'report.review': 'مراجعة قبل الإرسال',
    'report.fix_errors': 'توجد بيانات ناقصة، صحّح الحقول المعلّمة بالأحمر',
    'report.more_soon': 'قسم تفاصيل الحادث يُضاف في الخطوة القادمة',
    'report.sec_location': 'الموقع على الخريطة',
    'report.map_hint':
    'يُلتقط موقعك آليًا. اضغط على الخريطة لتغيير المكان، أو افتحها بملء الشاشة لتحديده بدقة.',
    'report.locate': 'تحديد موقعي',
    'report.locating': 'جارٍ تحديد الموقع…',
    'report.accuracy': 'الدقة ±{m} م',
    'report.gps_off':
    'خدمة الموقع مغلقة في الهاتف. شغّلها، أو حدّد المكان على الخريطة.',
    'report.gps_denied':
    'لا يوجد إذن بالموقع. اسمح به من إعدادات الهاتف، أو حدّد المكان على الخريطة.',
    'report.gps_failed':
    'تعذّر تحديد الموقع. حاول مرة أخرى، أو حدّد المكان على الخريطة.',
    'report.location_required': 'حدّد موقع البلاغ على الخريطة',
    'report.sec_photos': 'الصور',
    'report.photos_hint': 'اختياري: حتى 5 صور',
    'report.photos_max': 'الحد الأقصى 5 صور، أُضيف منها ما يتسع',
    'report.add_photo': 'إضافة صورة',
    'report.camera': 'الكاميرا',
    'report.gallery': 'المعرض',
    'report.review_title': 'مراجعة البلاغ',
    'report.edit': 'تعديل',
    'report.send': 'إرسال',
    'report.sending': 'جارٍ الإرسال…',
    'report.sent_title': 'تم إرسال البلاغ',
    'report.ref_no': 'الرقم المرجعي',
    'report.stage_site': 'بانتظار مراجعة منسق الموقع',
    'report.offline_send':
    'تعذّر الوصول إلى الخادم. تحقّق من الاتصال وحاول مرة أخرى.',
    'report.inc_soon':
    'قسم تفاصيل الحادث يُضاف في الخطوة القادمة، ولا يُرسل بلاغ الحادث قبله.',

    // مستوى الخطورة (الملحق أ)
    'risk.Low': 'منخفض',
    'risk.Medium': 'متوسط',
    'risk.High': 'عالٍ',

    // درجات الاحتمالية (الجدول أ-1)
    'lik.1': 'نادر: لم يحدث تقريبًا في الصناعة',
    'lik.2': 'غير مرجح: حدث سابقًا في الصناعة',
    'lik.3': 'ممكن: حدث سابقًا في الشركة',
    'lik.4': 'مرجح: يحدث في الشركة عدة مرات في السنة',
    'lik.5': 'شبه أكيد: يحدث في الموقع نفسه عدة مرات في السنة',

    // درجات الشدة (الجدول أ-1)
    'sev.1': 'بسيطة: إسعاف أولي (FAC)، أو ضرر بسيط',
    'sev.2': 'محدودة: علاج طبي (MTC)',
    'sev.3': 'متوسطة: عمل مقيد (RWDC)، أو تسرب محدود',
    'sev.4': 'كبيرة: إصابة مضيّعة للوقت (LTI)، أو حريق، أو تسرب كبير',
    'sev.5': 'كارثية: وفاة، أو عجز دائم، أو انفجار',

    // نوع الإجراء (UC-46)
    'action.Corrective': 'تصحيحي',
    'action.Preventive': 'وقائي',

    // مراحل المسار (SRS: تعريف «مراحل المسار»)
    'stage.Draft': 'مسودة',
    'stage.SiteReview': 'بانتظار مراجعة منسق الموقع',
    'stage.HQReview': 'قيد المراجعة في الإدارة',
    'stage.HQConfirm': 'قيد التأكيد',
    'stage.MonitorApproval': 'بانتظار اعتماد المراقب',
    'stage.ManagerApproval': 'بانتظار اعتماد المدير',
    'stage.InExecution': 'معتمد – قيد التنفيذ',
    'stage.Closed': 'مغلق',

    // قائمة البلاغات (FR-25)
    'list.empty': 'لم تُرسل بلاغات بعد',
    'list.load_failed': 'تعذّر تحميل البلاغات',
    'list.more': 'تحميل المزيد',
    'list.none_here': 'لا توجد بلاغات هنا',

    // المسودات والمزامنة (FR-22، FR-23، FR-25)
    'report.draft_saved': 'حُفظت المسودة على الجهاز',
    'sync.queued_title': 'حُفظ البلاغ على الجهاز',
    'sync.queued':
    'لا يوجد اتصال. البلاغ بانتظار المزامنة، ويُرسل تلقائيًا مرة واحدة عند عودة الاتصال.',
    'sync.sent': 'أُرسل البلاغ المحفوظ بالرقم {ref}',
    'sync.now': 'مزامنة الآن',
    'local.title': 'المسودات',
    'local.draft': 'مسودة',
    'local.pending': 'بانتظار المزامنة',
    'local.untitled': '(بدون وصف)',
    'local.delete_confirm': 'حذف هذه المسودة نهائيًا من الجهاز؟',
    'list.sent_title': 'المرسلة',

    // الخرائط
    'map.title': 'خريطة بلاغاتي',
    'map.empty': 'لا توجد بلاغات بإحداثيات بعد',
    'map.open': 'فتح الخريطة',
    'map.all': 'الكل',
    'map.pick_title': 'حرّك الخريطة لوضع الدبوس على مكان الحدث',
    'map.confirm': 'تأكيد المكان',

    // تفاصيل الحادث (FR-17، F-182)
    'inc.sec_title': 'تفاصيل الحادث',
    'inc.type': 'نوع الحادث',
    'inc.qty_bbl': 'الكمية المقدّرة',
    'inc.spilled': 'المادة المتسربة',
    'inc.gas_qty': 'كمية الغاز',
    'inc.harm_q': 'هل نتج عن الحادث مصاب؟',
    'inc.harm.None': 'لا يوجد',
    'inc.harm.Injury': 'إصابة',
    'inc.harm.OccupationalIllness': 'مرض مهني',
    'inc.injured_cat': 'فئة المصاب',
    'inc.grade': 'درجة الإصابة',
    'inc.illness_class': 'تصنيف المرض',
    'inc.injury_kind': 'نوع الإصابة',
    'inc.illness_kind': 'نوع المرض',
    'inc.lost_days': 'أيام العجز',
    'inc.urgent_note':
    'إصابة مضيّعة للوقت أو وفاة: يصل تنبيه عاجل للمراقب ومدير الإدارة فور الإرسال.',
    'inc.shutdown_q': 'هل أدّى الحادث إلى إيقاف تشغيل؟',
    'inc.no': 'لا',
    'inc.shutdown_type': 'نوع الإيقاف',
    'inc.shutdown_hours': 'مدة الإيقاف',
    'inc.function': 'النشاط (Function)',
    'inc.immediate_cause': 'السبب المباشر',
    'inc.cause_expl': 'توضيح السبب (اختياري)',
    'inc.u_bbl': 'برميل',
    'inc.u_mmscf': 'MMSCF',
    'inc.u_days': 'يوم',
    'inc.u_hours': 'ساعة',
    'inc.number_invalid': 'أدخل رقمًا صحيحًا',
    'inc.list_missing':
    'القائمة غير متوفرة. اتصل بالإنترنت وافتح النموذج من جديد لتحديث القوائم.',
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
    'common.retry': 'إعادة المحاولة',
    'common.required': 'هذا الحقل مطلوب',
    'common.save': 'حفظ',
    'common.delete': 'حذف',
    'common.ok': 'حسنًا',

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
    'home.view_all': 'View all',
    'home.no_reports': 'No reports yet',
    'home.no_reports_hint': 'Tap + below to log your first report',
    'home.no_review_hint': 'Reports sent by the specialist appear here for review',

    // Home dashboard (my reports stats)
    'home.total': 'Total reports',
    'home.in_review': 'In review',
    'home.in_exec': 'In execution',
    'home.closed': 'Closed',
    'home.stats': 'Reports by event date',
    'home.r7': '7 days',
    'home.r30': '30 days',
    'home.r90': '90 days',
    'home.reports_unit': 'reports',
    'home.by_type': 'By type',
    'home.status': 'Report status',
    'home.closure_rate': 'Closure rate',
    'home.my_reports': 'My reports',
    'home.of_100': 'of 100',
    'home.closed_of': '{c} of {t} reports closed',
    'home.peak': 'Peak: {n} reports on {d}',
    'home.no_activity': 'No reports in this period',

    'type.UA': 'Unsafe act',
    'type.UC': 'Unsafe condition',
    'type.NM': 'Near miss',
    'type.INC': 'Incident / injury',

    // Report form (feature 2): same columns as the company register
    'report.new': 'New report',
    'report.pick_type': 'Choose report type',
    'report.load_failed':
    'Could not load the form lists. Check your connection and try again.',
    'report.offline_lists': 'Offline: using lists saved on this device',
    'report.sec_event': 'Event',
    'report.sec_details': 'Details',
    'report.sec_classify': 'Classification',
    'report.sec_risk': 'Risk assessment',
    'report.sec_actions': 'Suggested actions',
    'report.domain': 'Domain',
    'report.date': 'Date',
    'report.time': 'Time (Hrs)',
    'report.event_site': 'Event Site',
    'report.location': 'Location',
    'report.equipment': 'Equipment Involved',
    'report.contractor': 'Contractor\'s Name',
    'report.activity': 'Activity',
    'report.event_dept': 'DEPT',
    'report.title': 'Brief Description',
    'report.description': 'Additional description (optional)',
    'report.potential': 'Potential Consequences',
    'report.immediate': 'Immediate action (optional)',
    'report.golden_rule': 'HSE Golden Rule (optional)',
    'report.golden_none': 'No golden rule',
    'report.department': 'Concerned Department',
    'report.none': 'N/A',
    'report.choose': 'Select',
    'report.future': 'The event time cannot be in the future',
    'report.risk_pick':
    'Tap the cell that matches the likelihood and severity',
    'report.risk_required': 'Select the risk level from the matrix',
    'report.matrix_axes': 'Rows: severity · Columns: likelihood',
    'report.likelihood': 'Likelihood',
    'report.severity': 'Severity',
    'report.risk_level': 'Risk level',
    'report.actions_hint':
    'Optional: a corrective or preventive action, with its department and due date',
    'report.add_action': 'Add action',
    'report.action_desc': 'Action description',
    'report.action_type': 'Action type',
    'report.action_dept': 'Responsible department',
    'report.action_due': 'Due date',
    'report.save_draft': 'Save draft',
    'report.review': 'Review before sending',
    'report.fix_errors': 'Some data is missing; fix the fields marked in red',
    'report.more_soon': 'Incident details are added in the next step',
    'report.sec_location': 'Location on map',
    'report.map_hint':
    'Your location is captured automatically. Tap the map to change it, or open it full screen to set it precisely.',
    'report.locate': 'My location',
    'report.locating': 'Getting location…',
    'report.accuracy': 'Accuracy ±{m} m',
    'report.gps_off':
    'Location service is off on the phone. Turn it on, or pick the spot on the map.',
    'report.gps_denied':
    'No location permission. Allow it in the phone settings, or pick the spot on the map.',
    'report.gps_failed':
    'Could not get the location. Try again, or pick the spot on the map.',
    'report.location_required': 'Set the report location on the map',
    'report.sec_photos': 'Photos',
    'report.photos_hint': 'Optional: up to 5 photos',
    'report.photos_max': 'Maximum 5 photos; only the ones that fit were added',
    'report.add_photo': 'Add photo',
    'report.camera': 'Camera',
    'report.gallery': 'Gallery',
    'report.review_title': 'Review report',
    'report.edit': 'Edit',
    'report.send': 'Send',
    'report.sending': 'Sending…',
    'report.sent_title': 'Report sent',
    'report.ref_no': 'Reference number',
    'report.stage_site': 'Awaiting site coordinator review',
    'report.offline_send':
    'Could not reach the server. Check the connection and try again.',
    'report.inc_soon':
    'Incident details are added in the next step; an incident report cannot be sent before that.',

    // Risk level (Appendix A)
    'risk.Low': 'Low',
    'risk.Medium': 'Medium',
    'risk.High': 'High',

    // Likelihood ratings (Table A-1)
    'lik.1': 'Rare: has almost never happened in the industry',
    'lik.2': 'Unlikely: has happened before in the industry',
    'lik.3': 'Possible: has happened before in the company',
    'lik.4': 'Likely: happens in the company several times a year',
    'lik.5': 'Almost certain: happens at the same site several times a year',

    // Severity ratings (Table A-1)
    'sev.1': 'Minor: first aid case (FAC), or minor damage',
    'sev.2': 'Limited: medical treatment case (MTC)',
    'sev.3': 'Moderate: restricted work (RWDC), or limited spill',
    'sev.4': 'Major: lost time injury (LTI), fire, or major spill',
    'sev.5': 'Catastrophic: fatality, permanent disability, or explosion',

    // Action type (UC-46)
    'action.Corrective': 'Corrective',
    'action.Preventive': 'Preventive',

    // Stages (SRS: path stages)
    'stage.Draft': 'Draft',
    'stage.SiteReview': 'Awaiting site coordinator review',
    'stage.HQReview': 'Under HQ review',
    'stage.HQConfirm': 'Under confirmation',
    'stage.MonitorApproval': 'Awaiting monitor approval',
    'stage.ManagerApproval': 'Awaiting manager approval',
    'stage.InExecution': 'Approved – in execution',
    'stage.Closed': 'Closed',

    // Reports list (FR-25)
    'list.empty': 'No reports sent yet',
    'list.load_failed': 'Could not load reports',
    'list.more': 'Load more',
    'list.none_here': 'No reports here',

    // Drafts and sync (FR-22, FR-23, FR-25)
    'report.draft_saved': 'Draft saved on this device',
    'sync.queued_title': 'Report saved on this device',
    'sync.queued':
    'No connection. The report is waiting to sync and will be sent automatically once the connection is back.',
    'sync.sent': 'Saved report sent with number {ref}',
    'sync.now': 'Sync now',
    'local.title': 'Drafts',
    'local.draft': 'Draft',
    'local.pending': 'Waiting to sync',
    'local.untitled': '(no description)',
    'local.delete_confirm': 'Delete this draft from the device permanently?',
    'list.sent_title': 'Sent',

    // Maps
    'map.title': 'My reports map',
    'map.empty': 'No reports with coordinates yet',
    'map.open': 'Open map',
    'map.all': 'All',
    'map.pick_title': 'Move the map to place the pin on the event spot',
    'map.confirm': 'Confirm location',

    // Incident details (FR-17, F-182)
    'inc.sec_title': 'Incident details',
    'inc.type': 'Incident type',
    'inc.qty_bbl': 'Estimated quantity',
    'inc.spilled': 'Spilled material',
    'inc.gas_qty': 'Gas quantity',
    'inc.harm_q': 'Did the incident cause harm to anyone?',
    'inc.harm.None': 'None',
    'inc.harm.Injury': 'Injury',
    'inc.harm.OccupationalIllness': 'Occupational illness',
    'inc.injured_cat': 'Injured person category',
    'inc.grade': 'Injury classification',
    'inc.illness_class': 'Illness classification',
    'inc.injury_kind': 'Type of injury',
    'inc.illness_kind': 'Type of illness',
    'inc.lost_days': 'Lost days',
    'inc.urgent_note':
    'Lost time injury or fatality: an urgent alert reaches the monitor and the department manager as soon as it is sent.',
    'inc.shutdown_q': 'Did the incident cause a shutdown?',
    'inc.no': 'No',
    'inc.shutdown_type': 'Shutdown type',
    'inc.shutdown_hours': 'Shutdown duration',
    'inc.function': 'Function',
    'inc.immediate_cause': 'Immediate cause',
    'inc.cause_expl': 'Cause explanation (optional)',
    'inc.u_bbl': 'bbl',
    'inc.u_mmscf': 'MMSCF',
    'inc.u_days': 'days',
    'inc.u_hours': 'hours',
    'inc.number_invalid': 'Enter a valid number',
    'inc.list_missing':
    'This list is not available. Connect to the internet and reopen the form to refresh the lists.',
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
    'common.retry': 'Retry',
    'common.required': 'This field is required',
    'common.save': 'Save',
    'common.delete': 'Delete',
    'common.ok': 'OK',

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