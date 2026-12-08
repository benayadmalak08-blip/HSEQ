<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('monthly_reports', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();      // الرقم المرجعي

            // العلاقات
            $table->string('site_code', 10);                               // الحقل
            $table->foreign('site_code')->references('code')->on('sites');
            $table->foreignId('created_by')->constrained('users');          // من أعدّه
            $table->foreignId('consolidated_monthly_id')->nullable()
                  ->constrained('consolidated_monthlies');                  // المجمّع اللي دخل فيه

            $table->char('month', 7);                                       // الشهر مثل 2026-12

            // الأقسام النصية
            $table->text('activities_summary')->nullable();                 // 1. ملخص الأنشطة
            $table->text('pending_issues')->nullable();                     // 2. المشاكل المعلقة

            // الأرقام اليدوية
            $table->decimal('work_hours_company', 12, 2)->nullable();       // ساعات العمل للشركة
            $table->decimal('work_hours_contractors', 12, 2)->nullable();   // ساعات العمل للمقاولين
            $table->decimal('waste_hazardous', 10, 2)->nullable();          // النفايات الخطرة
            $table->decimal('waste_non_hazardous', 10, 2)->nullable();      // النفايات غير الخطرة
            $table->json('radiation')->nullable();                          // الإشعاع
            $table->json('inspections')->nullable();                        // التفتيشات
            $table->json('hse_meetings')->nullable();                       // اجتماعات HSE
            $table->unsignedSmallInteger('drills_planned')->nullable();     // التمارين المخططة

            // المثبّت والمتعدد
            $table->json('weekly_sums')->nullable();  
                $table->json('frozen_figures')->nullable();   // أرقام البلاغات وLTIFR ومؤشر الشدة (تُثبَّت عند الاعتماد BR-19)                  // المجموع من الأسبوعي (يُثبَّت عند الإرسال FR-59)
            $table->json('flag_reasons')->nullable();                       // تبرير الأرقام اللافتة
            // المأخوذ من البلاغات وLTIFR ومؤشر الشدة ← مشتقة، ما تتحفظش

            $table->enum('stage', [
                'Draft', 'SiteReview', 'HQReview', 'HQConfirm',
                'MonitorApproval', 'ManagerApproval', 'Closed',
            ])->default('Draft');
            $table->text('return_reason')->nullable();
            $table->dateTime('arrived_at_hq')->nullable();                  // وقت الوصول للإدارة
            $table->text('late_reason')->nullable();
            $table->boolean('is_archived')->default(false);
            $table->timestamps();

            $table->unique(['site_code', 'month']);                         // ⚠️ افتراض: تقرير واحد للحقل في الشهر
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('monthly_reports');
    }
};