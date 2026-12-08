<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cases', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();   // الرقم المرجعي (يُعطى عند الإرسال)
            $table->uuid('client_id')->nullable()->unique();            // المعرّف المحلي من الهاتف (FR-24)

            // العلاقات
            $table->string('site_code', 10);                            // الحقل
            $table->foreign('site_code')->references('code')->on('sites');
            $table->string('case_type_code', 5);                        // النوع: UA, UC, NM, INC
            $table->foreign('case_type_code')->references('code')->on('case_types');
            $table->foreignId('golden_rule_id')->nullable()->constrained('golden_rules');      // القاعدة الذهبية
            $table->foreignId('concerned_department_id')->nullable()->constrained('departments'); // الجهة المعنية
            $table->foreignId('created_by')->nullable()->constrained('users');  // من سجّله (فارغ للمستورد)
            $table->foreignId('claimed_by')->nullable()->constrained('users');  // من استلمه في الإدارة
            $table->foreignId('import_file_id')->nullable()->constrained('import_files'); // ملف الاستيراد

            // بيانات البلاغ
            $table->string('title')->nullable();                        // العنوان
            $table->text('description')->nullable();                    // الوصف (اختياري)
            $table->enum('domain', ['Safety', 'Health', 'Environment'])->nullable(); // المجال
            $table->date('event_date')->nullable();                     // تاريخ الحدث
            $table->time('event_time')->nullable();                     // ساعة الحدث
            $table->string('event_site')->nullable();                   // الموقع (Event Site)
            $table->string('location')->nullable();                     // المكان داخل الحقل
            $table->decimal('latitude', 10, 7)->nullable();             // خط العرض
            $table->decimal('longitude', 10, 7)->nullable();            // خط الطول
            $table->string('equipment')->nullable();                    // المعدة المعنية
            $table->string('activity')->nullable();                     // النشاط وقت البلاغ
            $table->string('contractor_name')->nullable();              // اسم المقاول
            $table->text('potential_outcome')->nullable();              // النتيجة المحتملة (لغير الحادث)
            $table->text('immediate_action')->nullable();               // الإجراء الفوري
            $table->unsignedTinyInteger('likelihood')->nullable();      // الاحتمالية 1–5
            $table->unsignedTinyInteger('severity')->nullable();        // الشدة 1–5

            // المسار
            $table->enum('stage', [
                'Draft',            // مسودة
                'SiteReview',       // بانتظار مراجعة منسق الموقع
                'HQReview',         // قيد المراجعة في الإدارة
                'HQConfirm',        // قيد التأكيد
                'MonitorApproval',  // بانتظار اعتماد المراقب
                'ManagerApproval',  // بانتظار اعتماد المدير
                'InExecution',      // معتمد – قيد التنفيذ
                'Closed',           // مغلق
            ])->default('Draft');
            $table->text('return_reason')->nullable();                  // آخر سبب إرجاع
            $table->boolean('requires_actions')->default(true);         // «لا» = لا يتطلب إجراءً إضافيًا
            $table->boolean('is_imported')->default(false);             // مستورد
            $table->boolean('is_archived')->default(false);             // مؤرشف
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('cases');
    }
};