<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('golden_rules', function (Blueprint $table) {
            $table->id();
            $table->string('name')->unique();         // اسم القاعدة
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('golden_rules');
    }
};