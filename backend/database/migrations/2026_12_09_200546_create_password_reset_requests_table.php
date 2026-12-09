<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('password_reset_requests', function (Blueprint $table) {
            $table->id();
            $table->string('employee_no');                 // الرقم الوظيفي للي طلب
            $table->string('status')->default('pending');  // pending | resolved
            $table->foreignId('resolved_by')->nullable()   // أي مدير عالجه
                  ->constrained('users')->nullOnDelete();
            $table->timestamp('resolved_at')->nullable();  // وقت المعالجة
            $table->timestamps();                          // created_at = وقت الطلب
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('password_reset_requests');
    }
};