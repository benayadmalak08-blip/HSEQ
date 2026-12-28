<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * خانات من ملفات الشركة (HSE Management Data / Export_HSEman، والإجراء MOG-HSEQ-P-030):
 * - مجال التدقيق: Safety / Health / Environment / ProcessSafety / Quality / Integrated
 * - الجهة المدقَّقة: Company / Contractor
 * - الإجراء الوقائي لحالة عدم المطابقة (اختياري)
 * الأعمدة تقبل null للسجلات القديمة، والتطبيق يطلب المجال والجهة عند التسجيل.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('audits', function (Blueprint $table) {
            $table->enum('discipline', ['Safety', 'Health', 'Environment', 'ProcessSafety', 'Quality', 'Integrated'])
                ->nullable()->after('type');                     // مجال التدقيق
            $table->enum('auditee', ['Company', 'Contractor'])
                ->nullable()->after('discipline');               // الشركة أو المقاول
        });

        Schema::table('nonconformities', function (Blueprint $table) {
            $table->text('preventive_action')->nullable()->after('corrective_action');   // اختياري
        });
    }

    public function down(): void
    {
        Schema::table('audits', function (Blueprint $table) {
            $table->dropColumn(['discipline', 'auditee']);
        });
        Schema::table('nonconformities', function (Blueprint $table) {
            $table->dropColumn('preventive_action');
        });
    }
};