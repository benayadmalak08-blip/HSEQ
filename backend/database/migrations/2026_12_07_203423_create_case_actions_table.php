<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('case_actions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('case_id')->constrained('cases')->cascadeOnDelete();
            $table->foreignId('department_id')->constrained('departments');   // القسم المسؤول
            $table->text('description');                                       // الوصف
            $table->enum('type', ['Corrective', 'Preventive']);                // تصحيحي أو وقائي
            $table->date('due_date');                                          // الموعد النهائي
            $table->enum('closure_stage', [
                'NotSubmitted',          // لم يُرسل للمدير بعد
                'AwaitingManagerClose',  // تم التنفيذ – بانتظار إغلاق المدير
                'ReturnedToSpecialist',  // أرجعه المدير للأخصائي
                'Closed',                // مغلق
            ])->default('NotSubmitted');
            $table->text('manager_message')->nullable();     // رسالة الأخصائي للمدير
            $table->string('proof_photo_path')->nullable();
            
// صورة الإثبات
            
            $table->text('return_reason')->nullable();       // سبب الإرجاع من المدير
            $table->date('closed_at')->nullable();           // تاريخ الإغلاق
            $table->text('late_reason')->nullable();         // سبب التأخير (اختياري)
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('case_actions');
    }
};