<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('notifications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users');          // المستلم
            $table->nullableMorphs('subject');                           // العنصر اللي يفتحه الإشعار
            $table->enum('category', ['Urgent', 'Returned', 'New']);     // عاجل، مُرجَع، جديد
            $table->text('text');                                        // النص
            $table->boolean('is_read')->default(false);                  // مقروء
            $table->timestamps();                                        // created_at = الوقت
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('notifications');
    }
};