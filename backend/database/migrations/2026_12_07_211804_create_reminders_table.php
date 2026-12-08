<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('reminders', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users');                 // المستلم
            $table->foreignId('sent_by')->nullable()->constrained('users');     // المراقب (فارغ للآلي)
            $table->morphs('subject');                                          // العنصر اللي له موعد
            $table->enum('method', ['Automatic', 'Manual']);                    // آلي أو يدوي
            $table->text('text');                                               // النص
            $table->dateTime('sent_at');                                        // الوقت
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('reminders');
    }
};