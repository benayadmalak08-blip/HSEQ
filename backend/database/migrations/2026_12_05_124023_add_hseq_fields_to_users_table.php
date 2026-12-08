<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('employee_no', 20)->unique()->after('id');   // الرقم الوظيفي، وبه يدخل
            $table->string('first_name_en', 50)->after('name');         // الاسم الأول بالإنجليزية
            $table->enum('role', [
                'SiteReportsSpecialist',   // أخصائي التقارير – الموقع
                'SiteHSEQCoordinator',     // منسق HSEQ – الموقع
                'HQReportsSpecialist',     // أخصائي التقارير – الإدارة
                'HQCoordinator',           // منسق الإدارة
                'Monitor',                 // المراقب
                'DepartmentManager',       // مدير الإدارة
                'QualityCoordinator',      // منسق الجودة
                'SystemAdmin',             // مدير النظام
            ])->after('password');
            $table->string('site_code', 10)->nullable()->after('role');  // الحقل (لمستخدمي الحقل فقط)
            $table->foreign('site_code')->references('code')->on('sites');
            $table->boolean('is_active')->default(true);                // مفعّل أو معطّل
            $table->boolean('must_change_password')->default(true);     // يلزمه تغيير كلمة المرور المبدئية
            $table->dateTime('last_login_at')->nullable();              // وقت آخر دخول ناجح
            $table->unsignedTinyInteger('failed_attempts')->default(0); // محاولات الدخول الفاشلة
            $table->dateTime('locked_until')->nullable();               // نهاية إيقاف الدخول (15 دقيقة)
            $table->string('fcm_token')->nullable();                    // رمز الجهاز للإشعارات
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropForeign(['site_code']);
            $table->dropColumn([
                'employee_no', 'first_name_en', 'role', 'site_code', 'is_active',
                'must_change_password', 'last_login_at', 'failed_attempts',
                'locked_until', 'fcm_token',
            ]);
        });
    }
};