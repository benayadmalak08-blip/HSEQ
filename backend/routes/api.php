<?php
use App\Http\Controllers\Api\Hq\MapController;
use App\Http\Controllers\Api\Hq\StatsController;
use App\Http\Controllers\Api\Hq\ConsolidatedWeeklyController;
use App\Http\Controllers\Api\Hq\ConsolidatedWeeklyExportController;
use App\Http\Controllers\Api\Hq\ConsolidatedMonthlyController;
use App\Http\Controllers\Api\Hq\ConsolidatedMonthlyExportController;
use App\Http\Controllers\Api\Hq\ArchiveController as HqArchiveController;
use App\Http\Controllers\Api\Hq\ImportController;
use App\Http\Controllers\Api\Hq\LegacyReportController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DeviceTokenController;
use App\Http\Controllers\Api\ForgotPasswordController;
use App\Http\Controllers\Api\NotificationsController;
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\Admin\ListUsersController;
use App\Http\Controllers\Api\Admin\CreateUserController;
use App\Http\Controllers\Api\Admin\UpdateUserRoleController;
use App\Http\Controllers\Api\Admin\ToggleUserActiveController;
use App\Http\Controllers\Api\Admin\UpdateUserEmailController;
use App\Http\Controllers\Api\Admin\ArchiveStatusController;
use App\Http\Controllers\Api\Admin\SupportRequestsController;
use App\Http\Controllers\Api\SupportRequestController;
use App\Http\Controllers\Api\MyEmailController;
use App\Http\Controllers\Api\Admin\ListAuditLogsController;
use App\Http\Controllers\Api\Admin\SiteController;
use App\Http\Controllers\Api\Admin\DepartmentController;
use App\Http\Controllers\Api\Admin\GoldenRuleController;
use App\Http\Controllers\Api\Admin\CaseTypeController;
use App\Http\Controllers\Api\Admin\ToggleLookupController;
use App\Http\Controllers\Api\Admin\AdminStatsController;
use App\Http\Controllers\Api\Site\LookupsController;
use App\Http\Controllers\Api\Site\MyCasesController;
use App\Http\Controllers\Api\Site\MyCasesMapController;
use App\Http\Controllers\Api\Site\MyCasesStatsController;
use App\Http\Controllers\Api\Site\StoreCaseController;
use App\Http\Controllers\Api\Site\WeeklyReportController;
use App\Http\Controllers\Api\Site\MonthlyReportController;
use App\Http\Controllers\Api\Site\ResubmitCaseController;
use App\Http\Controllers\Api\Site\ThreadController;
use App\Http\Controllers\Api\Site\ShowMyCaseController;
use App\Http\Controllers\Api\Site\ArchiveController;
use App\Http\Controllers\Api\Site\ShowArchivedCaseController;
use App\Http\Controllers\Api\Site\ActionsController;
use App\Http\Controllers\Api\Site\ReviewController;
use App\Http\Controllers\Api\Site\ShowSiteCaseController;
use App\Http\Controllers\Api\Site\SiteCasesController;
use App\Http\Controllers\Api\Site\QualityController;
use App\Http\Controllers\Api\Hq\QualityReviewController;
use App\Http\Controllers\Api\Hq\OverviewController;
use App\Http\Controllers\Api\Hq\InboxController;
use App\Http\Controllers\Api\Hq\ShowCaseController;
use App\Http\Controllers\Api\Hq\CaseThreadController;
use App\Http\Controllers\Api\Hq\CaseReviewController;
use App\Http\Controllers\Api\Hq\RegistryController;
use App\Http\Controllers\Api\Hq\ActionReviewController;
use App\Http\Controllers\Api\Hq\ActionsListController;
use App\Http\Controllers\Api\Hq\WeeklyStatusController;
use App\Http\Controllers\Api\Hq\ShowWeeklyReportController;
use App\Http\Controllers\Api\Hq\ReportReviewController;
use App\Http\Controllers\Api\Hq\ReportExportController;
use App\Http\Controllers\Api\Hq\MonthlyStatusController;
use App\Http\Controllers\Api\Hq\ShowMonthlyReportController;
use App\Http\Controllers\Api\Hq\MonthlyFiguresController;
use App\Http\Controllers\Api\QualityThreadController;

Route::post('/login', [AuthController::class, 'login']);
// نسيت كلمة المرور: رمز للبريد ثم كلمة جديدة (محدودة المحاولات)
Route::post('/forgot-password', [ForgotPasswordController::class, 'sendCode'])->middleware('throttle:5,1');
Route::post('/reset-password', [ForgotPasswordController::class, 'reset'])->middleware('throttle:10,1');
// «هل تواجه مشكلة؟»: طلب مساعدة لمدير النظام من صفحة الدخول (3 طلبات في الساعة)
Route::post('/support-requests', [SupportRequestController::class, 'store'])->middleware('throttle:3,60');

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/change-password', [AuthController::class, 'changePassword']);
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
      // تغيير البريد من الإعدادات: رمز للبريد الجديد ثم التأكيد
    Route::post('/me/email/request', [MyEmailController::class, 'request'])->middleware('throttle:5,10');
    Route::post('/me/email/confirm', [MyEmailController::class, 'confirm'])->middleware('throttle:10,10');
    // تسجيل الهاتف لإشعارات Firebase
    Route::post('/device-token', DeviceTokenController::class);

    // الإشعارات (الجرس في الهاتف والويب)
    Route::get('/notifications', [NotificationsController::class, 'index']);
    Route::get('/notifications/unread-count', [NotificationsController::class, 'unreadCount']);
    Route::post('/notifications/read-all', [NotificationsController::class, 'markAllRead']);
    Route::post('/notifications/{id}/read', [NotificationsController::class, 'markRead'])->whereNumber('id');
});

// ---------- الحقل: تطبيق الهاتف ----------
// القوائم: للأخصائي والمنسق
Route::middleware(['auth:sanctum', 'role:SiteReportsSpecialist,SiteHSEQCoordinator'])->group(function () {
    Route::get('/lookups', LookupsController::class);

    // الأرشيف للقراءة فقط: حقل المستخدم (UC-25، FR-100، FR-101)
    Route::get('/archive/cases', [ArchiveController::class, 'cases']);
    Route::get('/archive/cases/{id}', ShowArchivedCaseController::class)->whereNumber('id');
    Route::get('/archive/reports', [ArchiveController::class, 'reports']);

    // إجراءات الحقل (UC-49): الأخصائي يؤكد التنفيذ، والمنسق يطّلع
    Route::get('/actions', [ActionsController::class, 'index']);
});
  
// تسجيل البلاغ: للأخصائي فقط (UC-45، الميزة 2)
Route::middleware(['auth:sanctum', 'role:SiteReportsSpecialist'])->group(function () {
    Route::post('/cases', StoreCaseController::class);
    Route::get('/cases/mine', MyCasesController::class);
    // أرقام الرئيسية
    Route::get('/cases/mine/stats', MyCasesStatsController::class);
    // خريطة البلاغات بألوان الخطورة
    Route::get('/cases/mine/map', MyCasesMapController::class);
    Route::get('/cases/mine/{id}', ShowMyCaseController::class)->whereNumber('id'); // تفاصيل بلاغ أرسله
    Route::post('/cases/mine/{id}/resubmit', ResubmitCaseController::class)->whereNumber('id'); // تعديل المُرجَع وإعادة إرساله
    
        // تأكيد تنفيذ إجراء (UC-14)
    Route::post('/actions/{id}/confirm', [ActionsController::class, 'confirm'])->whereNumber('id');
    });

// التقرير الأسبوعي للحقل: لأخصائي التقارير – الحقل فقط (UC-17، FR-47 إلى FR-52)
Route::middleware(['auth:sanctum', 'role:SiteReportsSpecialist'])->prefix('weekly-reports')->group(function () {
    Route::get('/', [WeeklyReportController::class, 'index']);                                  // تقارير الحقل + عدد كل حالة
    Route::get('/period', [WeeklyReportController::class, 'period']);                           // الأسبوع قبل الإنشاء
    Route::post('/', [WeeklyReportController::class, 'store']);                                 // إنشاء تقرير أسبوع مسودة
    Route::get('/{id}', [WeeklyReportController::class, 'show'])->whereNumber('id');            // التقرير كاملًا
    Route::put('/{id}', [WeeklyReportController::class, 'update'])->whereNumber('id');          // حفظ المسودة
    Route::post('/{id}/submit', [WeeklyReportController::class, 'submit'])->whereNumber('id');  // الإرسال لمنسق HSEQ – الحقل
});
// التقرير الشهري للحقل: لأخصائي التقارير – الحقل فقط (UC-36، FR-55 إلى FR-64)
Route::middleware(['auth:sanctum', 'role:SiteReportsSpecialist'])->prefix('monthly-reports')->group(function () {
    Route::get('/', [MonthlyReportController::class, 'index']);                                              // تقارير الحقل + عدد كل حالة
    Route::get('/period', [MonthlyReportController::class, 'period']);                                       // الشهر قبل الإنشاء
    Route::post('/', [MonthlyReportController::class, 'store']);                                             // إنشاء تقرير الشهر مسودة
    Route::get('/{id}', [MonthlyReportController::class, 'show'])->whereNumber('id');                        // التقرير كاملًا
    Route::put('/{id}', [MonthlyReportController::class, 'update'])->whereNumber('id');                      // حفظ المسودة
    Route::get('/{id}/weekly-activities', [MonthlyReportController::class, 'weeklyActivities'])->whereNumber('id'); // تعبئة من الأسبوعي
    Route::post('/{id}/submit', [MonthlyReportController::class, 'submit'])->whereNumber('id');              // الإرسال لمنسق HSEQ – الحقل
});
// مراجعة منسق HSEQ – الحقل: الإرسال للإدارة (UC-09) والإرجاع للأخصائي (UC-12)
Route::middleware(['auth:sanctum', 'role:SiteHSEQCoordinator'])->prefix('review')->group(function () {
    $only = ['type' => 'case|weekly_report|monthly_report', 'id' => '[0-9]+'];
    Route::get('/pending', [ReviewController::class, 'pending']);                                     // بانتظار مراجعتي
    Route::get('/cases', SiteCasesController::class);                                                // كل بلاغات الحقل (FR-26)
    Route::get('/weekly-reports', [WeeklyReportController::class, 'index']);                          // تقارير الحقل الأسبوعية
    Route::get('/monthly-reports', [MonthlyReportController::class, 'index']);                        // تقارير الحقل الشهرية
    Route::get('/cases/{id}', ShowSiteCaseController::class)->whereNumber('id');
    Route::get('/weekly-reports/{id}', [WeeklyReportController::class, 'show'])->whereNumber('id');   // تقرير أسبوعي للاطلاع
    Route::get('/monthly-reports/{id}', [MonthlyReportController::class, 'show'])->whereNumber('id'); // تقرير شهري للاطلاع
    Route::post('/{type}/{id}/forward', [ReviewController::class, 'forward'])->where($only);       // إرسال للإدارة
    Route::post('/{type}/{id}/return', [ReviewController::class, 'sendBack'])->where($only);       // إرجاع بسبب
});
// المسار والمحادثة لعنصر من الحقل: بلاغ أو تقرير أسبوعي (FR-76 إلى FR-81)
Route::middleware(['auth:sanctum', 'role:SiteReportsSpecialist,SiteHSEQCoordinator'])->prefix('threads')->group(function () {
        $only = ['type' => 'case|weekly_report|monthly_report', 'id' => '[0-9]+'];
    Route::get('/{type}/{id}/path', [ThreadController::class, 'path'])->where($only);          // المسار
    Route::get('/{type}/{id}/messages', [ThreadController::class, 'messages'])->where($only);  // رسائل المحادثة
    Route::post('/{type}/{id}/messages', [ThreadController::class, 'send'])->where($only);     // رسالة جديدة
});

// ---------- لوحة التحكم: الشاشات المشتركة لأدوار الإدارة ----------
// أخصائي التقارير – الإدارة، ومنسق الإدارة، والمراقب، ومدير الإدارة
Route::middleware(['auth:sanctum', 'role:HQReportsSpecialist,HQCoordinator,Monitor,DepartmentManager'])->prefix('hq')->group(function () {
    Route::get('/overview', [OverviewController::class, 'index']);         // UC-54: النظرة العامة
    Route::get('/overview/items', [OverviewController::class, 'items']);   // UC-54 2أ: عناصر الرقم
    Route::get('/inbox', [InboxController::class, 'index']);               // UC-41: الوارد
    Route::get('/inbox/count', [InboxController::class, 'count']);         // عدد الوارد بجانب اسمه في القائمة
    Route::get('/cases/{id}', ShowCaseController::class)->whereNumber('id');                  // UC-40: صفحة البلاغ
    Route::get('/threads/{type}/{id}/path', [CaseThreadController::class, 'path'])              // FR-38: المسار
        ->where(['type' => 'case|weekly_report|monthly_report', 'id' => '[0-9]+']);
    Route::get('/threads/{type}/{id}/messages', [CaseThreadController::class, 'messages'])          // FR-78: المحادثة
        ->where(['type' => 'case|weekly_report|monthly_report', 'id' => '[0-9]+']);
    Route::post('/threads/{type}/{id}/messages', [CaseThreadController::class, 'send'])             // FR-77: رسالة جديدة
        ->where(['type' => 'case|weekly_report|monthly_report', 'id' => '[0-9]+']);
    Route::post('/cases/{id}/claim', [CaseReviewController::class, 'claim'])->whereNumber('id');       // UC-48: الاستلام
    Route::post('/cases/{id}/forward', [CaseReviewController::class, 'forward'])->whereNumber('id');   // UC-10: الإحالة
    Route::post('/cases/{id}/approve', [CaseReviewController::class, 'approve'])->whereNumber('id');   // UC-11: الاعتماد النهائي
    Route::post('/cases/{id}/return', [CaseReviewController::class, 'sendBack'])->whereNumber('id');   // UC-12: الإرجاع
    Route::get('/registry', [RegistryController::class, 'index']);            // UC-21: سجل البلاغات
    Route::get('/registry/export', [RegistryController::class, 'export']);    // UC-52: تصدير Excel
    Route::get('/actions', ActionsListController::class);                    // UC-16: متابعة إجراءات الحقول
    Route::post('/actions/{id}/close', [ActionReviewController::class, 'close'])->whereNumber('id');       // UC-15: إغلاق الإجراء
    Route::post('/actions/{id}/return', [ActionReviewController::class, 'sendBack'])->whereNumber('id');   // UC-15 3أ: إرجاعه
    Route::get('/weekly', WeeklyStatusController::class);                    // UC-29: جدول حالة التقارير الأسبوعية + ما في المسار
    Route::get('/weekly-reports/{id}', ShowWeeklyReportController::class)->whereNumber('id');    // صفحة التقرير الأسبوعي
    $reports = ['type' => 'weekly_report|monthly_report', 'id' => '[0-9]+'];
    Route::post('/reports/{type}/{id}/forward', [ReportReviewController::class, 'forward'])->where($reports);   // FR-52: الإحالة
    Route::post('/reports/{type}/{id}/approve', [ReportReviewController::class, 'approve'])->where($reports);   // FR-52: الاعتماد
    Route::post('/reports/{type}/{id}/return', [ReportReviewController::class, 'sendBack'])->where($reports);   // FR-52: الإرجاع
    Route::get('/reports/{type}/{id}/export', ReportExportController::class)->where($reports);       // UC-18: تصدير Word / PDF
    Route::get('/monthly', MonthlyStatusController::class);                  // جدول حالة التقارير الشهرية + ما في المسار
    Route::get('/monthly-reports/{id}', ShowMonthlyReportController::class)->whereNumber('id');  // صفحة التقرير الشهري
    Route::get('/figures', [MonthlyFiguresController::class, 'index']);         // UC-37: الأرقام الشهرية
    Route::get('/figures/export', [MonthlyFiguresController::class, 'export']); // FR-68: تصدير Excel
    Route::get('/figures/series', [MonthlyFiguresController::class, 'series']); // رسم بند عبر الأشهر
    Route::get('/map', MapController::class);                                // FR-91: خريطة البلاغات
    Route::get('/stats', StatsController::class);                            // FR-92: الإحصائيات
    Route::get('/archive/cases', [HqArchiveController::class, 'cases']);      // FR-100/101: أرشيف البلاغات (كل الحقول)
    Route::get('/archive/reports', [HqArchiveController::class, 'reports']);  // أرشيف التقارير


    // التقرير الأسبوعي المجمّع (UC-50، UC-38، UC-63)
    Route::get('/consolidated-weekly', [ConsolidatedWeeklyController::class, 'index']);
    Route::post('/consolidated-weekly', [ConsolidatedWeeklyController::class, 'store']);
    Route::get('/consolidated-weekly/{id}', [ConsolidatedWeeklyController::class, 'show'])->whereNumber('id');
    Route::put('/consolidated-weekly/{id}', [ConsolidatedWeeklyController::class, 'update'])->whereNumber('id');
    Route::get('/consolidated-weekly/{id}/path', [ConsolidatedWeeklyController::class, 'path'])->whereNumber('id');
    Route::post('/consolidated-weekly/{id}/submit', [ConsolidatedWeeklyController::class, 'submit'])->whereNumber('id');
    Route::post('/consolidated-weekly/{id}/forward', [ConsolidatedWeeklyController::class, 'forward'])->whereNumber('id');
    Route::post('/consolidated-weekly/{id}/approve', [ConsolidatedWeeklyController::class, 'approve'])->whereNumber('id');
    Route::post('/consolidated-weekly/{id}/return', [ConsolidatedWeeklyController::class, 'sendBack'])->whereNumber('id');
        Route::get('/consolidated-weekly/{id}/export', ConsolidatedWeeklyExportController::class)->whereNumber('id');
        Route::post('/consolidated-weekly/{id}/remind-quality', [ConsolidatedWeeklyController::class, 'remindQuality'])->whereNumber('id');
        
    // التقرير الشهري المجمّع (HSEQ-MR)
    Route::get('/consolidated-monthly', [ConsolidatedMonthlyController::class, 'index']);
    Route::post('/consolidated-monthly', [ConsolidatedMonthlyController::class, 'store']);
    Route::get('/consolidated-monthly/{id}', [ConsolidatedMonthlyController::class, 'show'])->whereNumber('id');
    Route::put('/consolidated-monthly/{id}', [ConsolidatedMonthlyController::class, 'update'])->whereNumber('id');
    Route::get('/consolidated-monthly/{id}/path', [ConsolidatedMonthlyController::class, 'path'])->whereNumber('id');
    Route::get('/consolidated-monthly/{id}/export', ConsolidatedMonthlyExportController::class)->whereNumber('id');
    Route::post('/consolidated-monthly/{id}/submit', [ConsolidatedMonthlyController::class, 'submit'])->whereNumber('id');
    Route::post('/consolidated-monthly/{id}/forward', [ConsolidatedMonthlyController::class, 'forward'])->whereNumber('id');
    Route::post('/consolidated-monthly/{id}/approve', [ConsolidatedMonthlyController::class, 'approve'])->whereNumber('id');
    Route::post('/consolidated-monthly/{id}/return', [ConsolidatedMonthlyController::class, 'sendBack'])->whereNumber('id');
    });

// ---------- وحدة الجودة ----------
// ---------- الاستيراد والتقارير السابقة: أخصائي التقارير – الإدارة بس ----------
Route::middleware(['auth:sanctum', 'role:HQReportsSpecialist'])->prefix('hq')->group(function () {
    Route::get('/import/sites', [ImportController::class, 'sites']);                  // الحقول للاختيار
    Route::post('/import/check', [ImportController::class, 'check']);                 // UC-23: فحص سجل Excel
    Route::post('/import/run', [ImportController::class, 'run']);                     // UC-23: الاستيراد
    Route::get('/import/{token}/errors', [ImportController::class, 'errors']);        // UC-23 3ب: تنزيل الصفوف اللي تحتاج تصحيح
    Route::post('/legacy-reports', [LegacyReportController::class, 'store']);         // UC-24: إضافة تقرير PDF سابق
});
// منسق HSEQ – الحقل (تطبيق الهاتف): UC-19، UC-31، UC-32، UC-55، UC-30
Route::middleware(['auth:sanctum', 'role:SiteHSEQCoordinator'])->prefix('quality')->group(function () {
    Route::get('/audits', [QualityController::class, 'index']);                                            // التدقيقات وحالاتها + البحث
    Route::post('/audits', [QualityController::class, 'storeAudit']);                                      // تسجيل تدقيق
    Route::get('/audits/{id}', [QualityController::class, 'showAudit'])->whereNumber('id');                // التفاصيل
    Route::put('/audits/{id}', [QualityController::class, 'resubmitAudit'])->whereNumber('id');            // تصحيح المُرجَع
    Route::post('/audits/{id}/nonconformities', [QualityController::class, 'storeNcr'])->whereNumber('id'); // تسجيل حالة
    Route::get('/nonconformities/{id}', [QualityController::class, 'showNcr'])->whereNumber('id');
    Route::put('/nonconformities/{id}', [QualityController::class, 'resubmitNcr'])->whereNumber('id');
    Route::post('/nonconformities/{id}/close', [QualityController::class, 'closeNcr'])->whereNumber('id'); // إقفال الإجراء
    Route::get('/suggestions', [QualityController::class, 'suggestions']);                              // اقتراحات الموقع ورقم المعدة
    });
// المسار (التدقيق والحالة) والمحادثة (الحالة فقط): منسق الحقل والإدارة
Route::middleware(['auth:sanctum', 'role:SiteHSEQCoordinator,QualityCoordinator,DepartmentManager'])->prefix('quality')->group(function () {
    $only = ['type' => 'audit|nonconformity', 'id' => '[0-9]+'];
    Route::get('/{type}/{id}/path', [QualityThreadController::class, 'path'])->where($only);
    Route::get('/{type}/{id}/messages', [QualityThreadController::class, 'messages'])->where(['type' => 'nonconformity', 'id' => '[0-9]+']);
    Route::post('/{type}/{id}/messages', [QualityThreadController::class, 'send'])->where(['type' => 'nonconformity', 'id' => '[0-9]+']);
});
// الإدارة (API فقط حتى تُبنى شاشات الويب): منسق الجودة يحيل أو يُرجع، ومدير الإدارة يعتمد أو يُرجع
// أرقام الجودة للفترة: القسم 2 في التقرير الأسبوعي المجمّع (أدوار الإدارة)
Route::middleware(['auth:sanctum', 'role:HQReportsSpecialist,HQCoordinator,Monitor,DepartmentManager,QualityCoordinator'])
    ->get('/hq/quality/figures', [QualityReviewController::class, 'figures']);
    // UC-51: منسق الجودة يكتب القسم 12 في أقدم تقرير أسبوعي مجمّع ما اعتُمدش
Route::middleware(['auth:sanctum', 'role:QualityCoordinator'])->prefix('quality/consolidated-weekly')->group(function () {
    Route::get('/current', [ConsolidatedWeeklyController::class, 'qualityCurrent']);
    Route::put('/{id}', [ConsolidatedWeeklyController::class, 'quality'])->whereNumber('id');
        Route::get('/{id}', [ConsolidatedWeeklyController::class, 'qualityShow'])->whereNumber('id');
});
Route::middleware(['auth:sanctum', 'role:QualityCoordinator,DepartmentManager'])->prefix('hq/quality')->group(function () {
    $only = ['type' => 'audit|nonconformity', 'id' => '[0-9]+'];
    Route::get('/pending', [QualityReviewController::class, 'pending']);
    Route::get('/{type}/{id}', [QualityReviewController::class, 'show'])->where($only);
    Route::post('/{type}/{id}/forward', [QualityReviewController::class, 'forward'])->where($only);
    Route::post('/{type}/{id}/return', [QualityReviewController::class, 'sendBack'])->where($only);
});

Route::middleware(['auth:sanctum', 'admin'])->prefix('admin')->group(function () {
    Route::get('/users', ListUsersController::class);
    Route::post('/users', CreateUserController::class);
    Route::patch('/users/{user}', UpdateUserRoleController::class);
    Route::post('/users/{user}/toggle-active', ToggleUserActiveController::class);
    Route::patch('/users/{user}/email', UpdateUserEmailController::class);   // تعديل البريد الإلكتروني
    Route::get('/archiving', ArchiveStatusController::class);                  // UC-60: متابعة الأرشفة السنوية
    Route::get('/support-requests', [SupportRequestsController::class, 'index']);          // طلبات المساعدة
    Route::patch('/support-requests/{id}', [SupportRequestsController::class, 'update'])->whereNumber('id');
    Route::get('/audit-logs', ListAuditLogsController::class);
    Route::get('/stats', AdminStatsController::class);   // أرقام لوحة التحكم
    // الحقول
    Route::get('/sites', [SiteController::class, 'index']);
    Route::post('/sites', [SiteController::class, 'store']);
    Route::patch('/sites/{site}', [SiteController::class, 'update']);
    Route::delete('/sites/{site}', [SiteController::class, 'destroy']);

    // الأقسام
    Route::get('/departments', [DepartmentController::class, 'index']);
    Route::post('/departments', [DepartmentController::class, 'store']);
    Route::patch('/departments/{department}', [DepartmentController::class, 'update']);
    Route::delete('/departments/{department}', [DepartmentController::class, 'destroy']);

    // القواعد الذهبية
    Route::get('/golden-rules', [GoldenRuleController::class, 'index']);
    Route::post('/golden-rules', [GoldenRuleController::class, 'store']);
    Route::patch('/golden-rules/{goldenRule}', [GoldenRuleController::class, 'update']);
    Route::delete('/golden-rules/{goldenRule}', [GoldenRuleController::class, 'destroy']);

    // أنواع البلاغات (إضافة وتعديل فقط)
    Route::get('/case-types', [CaseTypeController::class, 'index']);
    Route::post('/case-types', [CaseTypeController::class, 'store']);
    Route::patch('/case-types/{caseType}', [CaseTypeController::class, 'update']);

    // إيقاف عنصر في أي قائمة ثابتة أو إعادة تفعيله
    Route::post('/{list}/{key}/toggle-active', ToggleLookupController::class)
        ->whereIn('list', ['sites', 'departments', 'golden-rules', 'case-types']);
});
