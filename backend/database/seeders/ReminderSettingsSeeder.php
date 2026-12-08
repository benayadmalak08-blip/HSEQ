<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class ReminderSettingsSeeder extends Seeder
{
    public function run(): void
    {
        $monitorId = DB::table('users')->where('role', 'Monitor')->value('id');

        DB::table('reminder_settings')->insert([
            'updated_by'   => $monitorId,
            'days_before'  => 2,
            'repeat_every' => 2,
            'created_at'   => now(),
            'updated_at'   => now(),
        ]);
    }
}