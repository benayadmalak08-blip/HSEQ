<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    // مسار البلاغ أو التقرير: كل انتقال بين المراحل سطر (تبويب «المسار» في UC-40)
    public function up(): void
    {
        Schema::create('stage_transitions', function (Blueprint $table) {
            $table->id();
            $table->morphs('subject');                                   // البلاغ أو التقرير (case، weekly_report، monthly_report)
            $table->string('from_stage', 30)->nullable();                // من مرحلة (فارغ عند الإرسال الأول)
            $table->string('to_stage', 30);                              // إلى مرحلة
            $table->foreignId('user_id')->nullable()->constrained('users'); // المنفّذ (فارغ للعملية الآلية)
            $table->text('note')->nullable();                            // ملاحظة، مثل سبب الإرجاع
            $table->boolean('is_automatic')->default(false);             // نفّذها النظام وحده
            $table->dateTime('at');                                      // وقت الانتقال
            // بدون updated_at: السطر لا يُعدَّل ولا يُحذف
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('stage_transitions');
    }
};