<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// إيقاف عناصر القوائم الثابتة بدل حذفها:
// العنصر الموقوف يختفي من نماذج الإدخال الجديدة، ويبقى في البلاغات القديمة والإحصائيات
return new class extends Migration
{
    private array $tables = ['sites', 'departments', 'golden_rules', 'case_types'];

    public function up(): void
    {
        foreach ($this->tables as $t) {
            Schema::table($t, function (Blueprint $table) {
                $table->boolean('is_active')->default(true)->after('name');   // مفعّل أو موقوف
            });
        }
    }

    public function down(): void
    {
        foreach ($this->tables as $t) {
            Schema::table($t, function (Blueprint $table) {
                $table->dropColumn('is_active');
            });
        }
    }
};