<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('import_files', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users');   // من استورده
            $table->string('file_name');                           // اسم الملف
            $table->dateTime('imported_at');                       // وقت الاستيراد
            $table->unsignedInteger('row_count');                  // عدد الصفوف
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('import_files');
    }
};