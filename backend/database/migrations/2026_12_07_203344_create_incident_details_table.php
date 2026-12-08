<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('incident_details', function (Blueprint $table) {
            // كينونة ضعيفة: مفتاحها هو رقم البلاغ نفسه
            $table->foreignId('case_id')->primary()->constrained('cases')->cascadeOnDelete();

            // 1. نوع الحادث
            $table->string('incident_type')->nullable();          // Fire, Vehicle incident, Oil leak...
            $table->decimal('estimated_qty_bbl', 10, 2)->nullable(); // الكمية بالبرميل (تسرب نفط)
            $table->string('spilled_material')->nullable();       // المادة المتسربة (حادث بيئي)
            $table->decimal('gas_qty_mmscf', 10, 3)->nullable();  // كمية الغاز (تسرب غاز)

            // 2. المصاب
            $table->enum('harm_type', ['None', 'Injury', 'OccupationalIllness'])->default('None'); // نوع الضرر
            $table->string('injured_category')->nullable();      // موظف شركة، مقاول، طرف ثالث
            $table->string('grade_or_class')->nullable();        // FAC, MTC, RWDC, LTI, FAT أو تصنيف المرض
            $table->string('injury_kind')->nullable();           // نوع الإصابة أو المرض
            $table->unsignedSmallInteger('lost_days')->nullable(); // أيام العجز

            // 3. الإيقاف
            $table->boolean('caused_shutdown')->default(false);  // أدى لإيقاف
            $table->string('shutdown_type')->nullable();         // نوع الإيقاف
            $table->decimal('shutdown_hours', 8, 2)->nullable(); // مدة الإيقاف بالساعات

            // النشاط والسبب
            $table->string('function')->nullable();              // النشاط (Function)
            $table->string('immediate_cause')->nullable();       // السبب المباشر
            $table->text('cause_explanation')->nullable();       // توضيح السبب
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('incident_details');
    }
};