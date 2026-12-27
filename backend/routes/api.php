<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DeviceTokenController;
use App\Http\Controllers\Api\ForgotPasswordController;
use App\Http\Controllers\Api\NotificationsController;
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\Admin\ListUsersController;
use App\Http\Controllers\Api\Admin\CreateUserController;
use App\Http\Controllers\Api\Admin\UpdateUserRoleController;
use App\Http\Controllers\Api\Admin\ToggleUserActiveController;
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

Route::post('/login', [AuthController::class, 'login']);
// نسيت كلمة المرور: رمز للبريد ثم كلمة جديدة (محدودة المحاولات)
Route::post('/forgot-password', [ForgotPasswordController::class, 'sendCode'])->middleware('throttle:5,1');
Route::post('/reset-password', [ForgotPasswordController::class, 'reset'])->middleware('throttle:10,1');

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/change-password', [AuthController::class, 'changePassword']);
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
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
    Route::get('/pending', [ReviewController::class, 'pending']);
    Route::get('/cases', SiteCasesController::class);                                                // كل بلاغات الحقل (FR-26)
    Route::get('/weekly-reports', [WeeklyReportController::class, 'index']);                          // تقارير الحقل الأسبوعية
    Route::get('/monthly-reports', [MonthlyReportController::class, 'index']);                        // تقارير الحقل الشهرية                                  // بانتظار مراجعتي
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

Route::middleware(['auth:sanctum', 'admin'])->prefix('admin')->group(function () {
    Route::get('/users', ListUsersController::class);
    Route::post('/users', CreateUserController::class);
    Route::patch('/users/{user}', UpdateUserRoleController::class);
    Route::post('/users/{user}/toggle-active', ToggleUserActiveController::class);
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