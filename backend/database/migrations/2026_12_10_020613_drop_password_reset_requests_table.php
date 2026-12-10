<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// «طلبات إعادة التعيين» ما عادتش مستخدمة: الاستعادة صارت برمز البريد في جدول password_reset_tokens
return new class extends Migration
{
    public function up(): void
    {
        Schema::dropIfExists('password_reset_requests');
    }

    public function down(): void
    {
        Schema::create('password_reset_requests', function (Blueprint $table) {
            $table->id();
            $table->string('employee_no');
            $table->string('status')->default('pending');
            $table->foreignId('resolved_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('resolved_at')->nullable();
            $table->timestamps();
        });
    }
};