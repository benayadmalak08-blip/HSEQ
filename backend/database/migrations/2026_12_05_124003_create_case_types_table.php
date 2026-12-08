<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('case_types', function (Blueprint $table) {
            $table->string('code', 5)->primary();     // UA, UC, NM, INC
            $table->string('name');                   // اسم النوع
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('case_types');
    }
};