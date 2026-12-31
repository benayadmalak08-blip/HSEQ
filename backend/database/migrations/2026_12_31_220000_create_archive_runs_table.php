<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// UC-60 / FR-127: نتيجة كل أرشفة سنوية (التاريخ وعدد العناصر المنقولة لكل نوع)
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('archive_runs', function (Blueprint $table) {
            $table->id();
            $table->unsignedSmallInteger('year');                 // سنة الإغلاق اللي تأرشفت
            $table->unsignedInteger('cases')->default(0);
            $table->unsignedInteger('weekly_reports')->default(0);
            $table->unsignedInteger('monthly_reports')->default(0);
            $table->unsignedInteger('total')->default(0);
            $table->boolean('is_automatic')->default(true);       // من الجدولة (1 يناير) أو يدوي من الأمر
            $table->timestamp('ran_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('archive_runs');
    }
};