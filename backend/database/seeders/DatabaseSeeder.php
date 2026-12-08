<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->call([
            LookupSeeder::class,           // الحقول والأقسام والقواعد الذهبية وأنواع البلاغات
            UserSeeder::class,             // مستخدم تجريبي لكل دور
            ReminderSettingsSeeder::class, // قواعد التذكير (2 و2)
        ]);
    }
}