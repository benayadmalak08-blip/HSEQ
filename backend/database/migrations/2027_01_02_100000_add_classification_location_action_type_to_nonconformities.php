<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// خانات سجل الشركة MOG-HSEQ-F-122 (Observation and Non-Conformance Register)
// الحالات القديمة تقعد null في الثلاثة
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->enum('classification', ['Major', 'Minor', 'Observation'])
                ->nullable()->after('title');                                   // التصنيف (Classification)
            $table->string('location', 255)->nullable()->after('classification'); // الموقع / رقم المعدة (Location)
            $table->enum('action_type', ['RepairRework', 'Replace', 'UseAsIs', 'Scrap', 'Other'])
                ->nullable()->after('preventive_action');                       // نوع الإجراء (Action Type)
        });
    }

    public function down(): void
    {
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->dropColumn(['classification', 'location', 'action_type']);
        });
    }
};