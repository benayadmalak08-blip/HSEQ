<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('chats', function (Blueprint $table) {
            $table->id();
            $table->morphs('subject');                       // العنصر: بلاغ أو تقرير أسبوعي أو شهري أو حالة عدم مطابقة
            $table->dateTime('opened_at');                   // وقت الفتح
            $table->timestamps();

            $table->unique(['subject_type', 'subject_id']);  // 1:1 — محادثة وحدة لكل عنصر
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('chats');
    }
};