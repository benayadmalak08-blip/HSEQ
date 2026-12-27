<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// الإشعار يطلب تصرّفًا من مستلمه (مثل: بلاغ بانتظار مراجعته، أو بلاغ أُرجع إليه).
// يبقى «يحتاج تصرفك» ما دام العنصر في مرحلة المستلم، ثم يصير «تم» تلقائيًا.
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('notifications', function (Blueprint $table) {
            $table->boolean('needs_action')->default(false)->after('is_read');
        });
    }

    public function down(): void
    {
        Schema::table('notifications', function (Blueprint $table) {
            $table->dropColumn('needs_action');
        });
    }
};