<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class UserSeeder extends Seeder
{
    public function run(): void
    {
        $now = now();

        // [الرقم الوظيفي, الاسم الثلاثي, الاسم الأول بالإنجليزية, الدور, الحقل]
        $users = [
            ['1001', 'سالم الورفلي',  'Salem',   'SiteReportsSpecialist', 'MCX'],
            ['1002', 'هند الزاوي',    'Hind',    'SiteHSEQCoordinator',   'MCX'],
            ['1003', 'أحمد بن علي',   'Ahmed',   'HQReportsSpecialist',   null],
            ['1004', 'مريم الشريف',   'Maryam',  'HQCoordinator',         null],
            ['1005', 'خالد المصراتي', 'Khaled',  'Monitor',               null],
            ['1006', 'فتحي القماطي',  'Fathi',   'DepartmentManager',     null],
            ['1007', 'نور الهوني',    'Nour',    'QualityCoordinator',    null],
            ['1008', 'يوسف عمر',      'Youssef', 'SystemAdmin',           null],
        ];

        foreach ($users as [$no, $name, $first, $role, $site]) {
            DB::table('users')->insert([
                'employee_no'          => $no,
                'name'                 => $name,
                'first_name_en'        => $first,
                'email'                => strtolower($first) . '@hseq.test',
                'password'             => Hash::make($first . $no),   // مثال: Salem1001
                'role'                 => $role,
                'site_code'            => $site,
                'is_active'            => true,
                'must_change_password' => true,
                'created_at'           => $now,
                'updated_at'           => $now,
            ]);
        }
    }
}