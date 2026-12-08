<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('consolidated_weeklies', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();      // الرقم المرجعي
            $table->foreignId('created_by')->constrained('users');          // من أنشأه
            $table->date('period_from');                                    // من
            $table->date('period_to');                                      // إلى

            // الأقسام اليدوية
            $table->text('audit_notes')->nullable();                        // 2. ملاحظات التدقيقات
            $table->text('tripoli_activities')->nullable();                 // 10. أنشطة طرابلس
            $table->text('benghazi_activities')->nullable();                // 11. أنشطة بنغازي
            $table->text('quality_activities')->nullable();                 // 12. أنشطة الجودة
            $table->text('environment')->nullable();                        // 13. قسم البيئة

            // الأقسام الآلية 1، 3–9، 14 (تُثبَّت عند الاعتماد FR-74)
            $table->json('auto_sections')->nullable();

            $table->enum('stage', [
                'Preparation',      // الإعداد
                'HQConfirm',        // قيد التأكيد
                'MonitorApproval',  // بانتظار اعتماد المراقب
                'ManagerApproval',  // بانتظار اعتماد المدير
                'Closed',           // مغلق
            ])->default('Preparation');
            $table->text('return_reason')->nullable();                      // آخر سبب إرجاع
            $table->dateTime('approved_at')->nullable();                    // وقت الاعتماد
            $table->text('late_reason')->nullable();                        // سبب التأخير
            $table->timestamps();   
            $table->unique('period_from');   // FR-75: تقرير مجمّع واحد للأسبوع                                        // created_at = وقت الإنشاء
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('consolidated_weeklies');
    }
};