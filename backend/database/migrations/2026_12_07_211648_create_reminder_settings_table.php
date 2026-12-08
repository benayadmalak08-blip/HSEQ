<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('reminder_settings', function (Blueprint $table) {
            $table->id();
            $table->foreignId('updated_by')->constrained('users');          // المراقب اللي ضبطها
            $table->unsignedTinyInteger('days_before')->default(2);         // أيام التذكير قبل الموعد
            $table->unsignedTinyInteger('repeat_every')->default(2);        // تكرار التذكير بعد الموعد
            $table->timestamps();                                           // updated_at = وقت آخر تعديل
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('reminder_settings');
    }
};