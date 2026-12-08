<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('consolidated_monthlies', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();      // الرقم المرجعي
            $table->foreignId('created_by')->constrained('users');          // من أنشأه
            $table->char('month', 7);                                       // الشهر مثل 2026-12
            $table->text('field_activities')->nullable();                   // 1. أنشطة كل حقل
            $table->json('auto_sections')->nullable();                      // الأقسام 2–4 (تُثبَّت عند الاعتماد)

            $table->enum('stage', [
                'Preparation', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'Closed',
            ])->default('Preparation');
            $table->text('return_reason')->nullable();
            $table->dateTime('approved_at')->nullable();
            $table->text('late_reason')->nullable();
            $table->timestamps();
            $table->unique('month');         // FR-75: تقرير مجمّع واحد للشهر
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('consolidated_monthlies');
    }
};