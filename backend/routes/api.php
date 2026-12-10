<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ForgotPasswordController;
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

Route::post('/login', [AuthController::class, 'login']);
// نسيت كلمة المرور: رمز للبريد ثم كلمة جديدة (محدودة المحاولات)
Route::post('/forgot-password', [ForgotPasswordController::class, 'sendCode'])->middleware('throttle:5,1');
Route::post('/reset-password', [ForgotPasswordController::class, 'reset'])->middleware('throttle:10,1');

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/change-password', [AuthController::class, 'changePassword']);
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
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