<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// تعديل خانات سجل الشركة F-122 بعد التجربة:
// - «الموقع» و«رقم المعدة» خانتين منفصلتين بدل خانة وحدة
// - «نوع الإجراء» انحذف (غير واضح، والإجراء التصحيحي والوقائي مكتوبين نصًا)
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->string('equipment_tag', 100)->nullable()->after('location');   // رقم المعدة، مثل 52-581-VE-001
        });
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->dropColumn('action_type');
        });
    }

    public function down(): void
    {
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->enum('action_type', ['RepairRework', 'Replace', 'UseAsIs', 'Scrap', 'Other'])
                ->nullable()->after('preventive_action');
        });
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->dropColumn('equipment_tag');
        });
    }
};