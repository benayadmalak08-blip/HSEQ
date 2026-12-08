<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('audits', function (Blueprint $table) {
            $table->id();
            $table->string('reference_no', 30)->nullable()->unique();   // الرقم المرجعي

            $table->string('site_code', 10);                            // الحقل
            $table->foreign('site_code')->references('code')->on('sites');
            $table->foreignId('created_by')->constrained('users');       // منسق الموقع اللي سجّله

            $table->enum('type', ['Internal', 'External']);              // داخلي أو خارجي
            $table->string('topic');                                     // الموضوع
            $table->date('audit_date');                                  // التاريخ
            $table->string('team');                                      // فريق التدقيق
            $table->text('result');                                      // النتيجة

            $table->enum('stage', [
                'SiteCoordinator',   // لدى منسق الموقع
                'QualityReview',     // قيد مراجعة منسق الجودة
                'ManagerApproval',   // بانتظار اعتماد المدير
                'Closed',            // مغلق
            ])->default('SiteCoordinator');
            $table->text('return_reason')->nullable();                   // آخر سبب إرجاع
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audits');
    }
};