<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('weekly_reports', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();      // الرقم المرجعي

            // العلاقات
            $table->string('site_code', 10);                               // الحقل
            $table->foreign('site_code')->references('code')->on('sites');
            $table->foreignId('created_by')->constrained('users');          // من أعدّه
            $table->foreignId('consolidated_weekly_id')->nullable()
                  ->constrained('consolidated_weeklies');                   // المجمّع اللي دخل فيه

            $table->date('period_from');                                    // من (الأحد)
            $table->date('period_to');                                      // إلى (السبت)

            // الأقسام اليدوية (FigureTable = JSON)
            $table->json('health')->nullable();                             // 2. الصحة
            $table->json('training_hours')->nullable();                     // 4. ساعات التدريب
            $table->json('drills')->nullable();                             // 5. التمارين
            $table->json('certificates')->nullable();                       // 6. الشهادات
            $table->json('work_permits')->nullable();                       // 7. تصاريح العمل
            $table->text('activities')->nullable();                         // 9. الأنشطة (إلزامي عند الإرسال FR-49)
            // الأقسام 1 و3 و10 مشتقة من البلاغات ← ما تتحفظش

            $table->enum('stage', [
                'Draft', 'SiteReview', 'HQReview', 'HQConfirm',
                'MonitorApproval', 'ManagerApproval', 'Closed',
            ])->default('Draft');
            $table->text('return_reason')->nullable();                      // آخر سبب إرجاع
            $table->dateTime('arrived_at_hq')->nullable();                  // وقت الوصول للإدارة
            $table->text('late_reason')->nullable();                        // سبب التأخير
            $table->boolean('is_archived')->default(false);                 // مؤرشف
            $table->timestamps();

            $table->unique(['site_code', 'period_from']);                   // ⚠️ افتراض: تقرير واحد للحقل في الأسبوع
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('weekly_reports');
    }
};