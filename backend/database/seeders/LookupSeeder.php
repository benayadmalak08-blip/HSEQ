<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class LookupSeeder extends Seeder
{
    public function run(): void
    {
        $now = now();

        // الحقول الستة
        $sites = [
            ['code' => 'MCX',    'name' => 'Mellitah Complex'],
            ['code' => 'Wafa',   'name' => 'Wafa Field'],
            ['code' => 'SPF',    'name' => 'Sabratha Platform'],
            ['code' => 'A100',   'name' => 'Abu-Attifel (A100)'],
            ['code' => 'Elfeel', 'name' => 'Elfeel Field'],
            ['code' => 'Bouri',  'name' => 'Bouri Field'],
        ];
        foreach ($sites as $s) {
            DB::table('sites')->insert($s + ['created_at' => $now, 'updated_at' => $now]);
        }

        // الأقسام
        $departments = [
            'الصيانة', 'الخدمات العامة', 'الإنتاج', 'التشغيل', 'المخازن واللوجستيات',
            'الحفر', 'البحرية', 'HSEQ', 'الهندسة', 'المشاريع',
            'الاتصالات وتقنية المعلومات', 'الأمن', 'الجيولوجيا والمكامن',
            'غرفة التحكم المركزية (CCR)', 'التموين', 'المقاول',
        ];
        foreach ($departments as $d) {
            DB::table('departments')->insert(['name' => $d, 'created_at' => $now, 'updated_at' => $now]);
        }

        // القواعد الذهبية
        $rules = [
            'Fire Safety', 'House Keeping', 'Excavation Safety', 'Lifting Operations',
            'Occupational Safety', 'Working at Height', 'Confined Space', 'Energy Isolation (LOTO)',
        ];
        foreach ($rules as $r) {
            DB::table('golden_rules')->insert(['name' => $r, 'created_at' => $now, 'updated_at' => $now]);
        }

        // أنواع البلاغ
        $types = [
            ['code' => 'UA',  'name' => 'سلوك غير آمن'],
            ['code' => 'UC',  'name' => 'وضع غير آمن'],
            ['code' => 'NM',  'name' => 'حادث وشيك'],
            ['code' => 'INC', 'name' => 'حادث / إصابة'],
        ];
        foreach ($types as $t) {
            DB::table('case_types')->insert($t + ['created_at' => $now, 'updated_at' => $now]);
        }
    }
}