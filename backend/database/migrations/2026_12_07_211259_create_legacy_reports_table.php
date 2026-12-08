<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('legacy_reports', function (Blueprint $table) {
            $table->id();
            $table->string('site_code', 10);                          // الحقل
            $table->foreign('site_code')->references('code')->on('sites');
            $table->foreignId('created_by')->constrained('users');     // من أضافه
            $table->enum('type', ['Weekly', 'Monthly']);               // أسبوعي أو شهري
            $table->string('period_text');                             // الفترة مثل «الأسبوع 50 – 2025»
            $table->string('pdf_path');                                // مسار ملف PDF
            // بدون timestamps: وقت الإضافة يُحفظ في سجل التدقيق
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('legacy_reports');
    }
};