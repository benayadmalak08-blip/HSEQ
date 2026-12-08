<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained('users');  // المنفّذ (فارغ للعملية الآلية)
                     
            $table->string('description');                                   // وصف العملية
            $table->boolean('is_automatic')->default(false);                 // عملية نفّذها النظام وحده
            $table->dateTime('at');                                          // وقت العملية
            // بدون updated_at: السطر لا يُعدَّل ولا يُحذف
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audit_logs');
    }
};