<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('nonconformities', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();   // الرقم المرجعي

            // العلاقات
            $table->foreignId('audit_id')->constrained('audits');        // التدقيق اللي طلعت فيه
            $table->foreignId('created_by')->constrained('users');       // منسق الموقع اللي سجّلها
            $table->foreignId('department_id')->constrained('departments'); // القسم المسؤول عن الإجراء

            // بيانات الحالة
            $table->date('nc_date');                                     // التاريخ
            $table->string('title');                                     // العنوان
            $table->text('description');                                 // الوصف
            $table->text('corrective_action');                           // الإجراء التصحيحي
            $table->date('due_date')->nullable();                        // موعد الإقفال (اختياري – A-14)
            // «المصدر» مشتق من التدقيق ← ما يتحفظش

            // الإقفال
            $table->text('what_was_done')->nullable();                   // ما تم
            $table->string('proof_photo_path')->nullable();              // صورة الإثبات (إلزامية عند الإقفال)
            $table->date('closed_at')->nullable();                       // تاريخ الإقفال
            $table->text('late_reason')->nullable();                     // سبب التأخير

            $table->enum('stage', [
                'SiteCoordinator',   // لدى منسق الموقع
                'QualityReview',     // قيد مراجعة منسق الجودة
                'ManagerApproval',   // بانتظار اعتماد المدير
                'InExecution',       // معتمد – قيد التنفيذ
                'Closed',            // مغلق
            ])->default('SiteCoordinator');
            $table->text('return_reason')->nullable();                   // آخر سبب إرجاع
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('nonconformities');
    }
};