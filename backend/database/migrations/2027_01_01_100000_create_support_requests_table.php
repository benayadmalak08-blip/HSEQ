<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// «هل تواجه مشكلة؟»: طلبات المساعدة من صفحة الدخول إلى مدير النظام
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('support_requests', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 20)->unique();                       // SUP-2027-0001
            $table->string('employee_no', 20);                                  // كما كتبه الموظف
            $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete(); // لو الرقم موجود
            $table->enum('category', ['inactive', 'email', 'login', 'other']);
            $table->text('message');
            $table->enum('status', ['New', 'InProgress', 'Closed'])->default('New');
            $table->text('reply')->nullable();
            $table->foreignId('replied_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('replied_at')->nullable();
            $table->string('ip', 45)->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('support_requests');
    }
};