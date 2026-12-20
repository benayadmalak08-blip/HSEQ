<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('cases', function (Blueprint $table) {
            // قسم الحدث: عمود DEPT في سجلات الشركة (فارغ في البلاغات القديمة والمستوردة)
            $table->foreignId('event_department_id')
                ->nullable()
                ->after('concerned_department_id')
                ->constrained('departments');
        });
    }

    public function down(): void
    {
        Schema::table('cases', function (Blueprint $table) {
            $table->dropConstrainedForeignId('event_department_id');
        });
    }
};