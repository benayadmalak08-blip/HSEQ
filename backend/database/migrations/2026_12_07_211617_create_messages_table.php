<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('messages', function (Blueprint $table) {
            $table->id();
            $table->foreignId('chat_id')->constrained('chats')->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained('users');  // الكاتب (فارغ لرسالة النظام)
            $table->text('text');                                            // النص
            $table->string('stage_at_time', 30);                             // المرحلة وقتها
            $table->boolean('is_system')->default(false);                    // رسالة نظام
            $table->dateTime('sent_at');                                     // الوقت
            // بدون updated_at: الرسالة لا تُعدَّل ولا تُحذف
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('messages');
    }
};