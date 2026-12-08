<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('case_edits', function (Blueprint $table) {
            $table->id();
            $table->foreignId('case_id')->constrained('cases')->cascadeOnDelete();
            $table->foreignId('user_id')->constrained('users');   // من أجرى التعديل
            $table->string('field');                               // البيان المعدّل
            $table->text('old_value')->nullable();                 // القيمة السابقة
            $table->text('new_value')->nullable();                 // القيمة الجديدة
            $table->text('reason')->nullable();                    // سبب التعديل (إلزامي للإدارة)
            $table->dateTime('edited_at');                         // الوقت
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('case_edits');
    }
};