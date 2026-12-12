<?php

namespace App\Support;

use Illuminate\Support\Facades\Schema;

class TableRow
{
    private static array $columns = [];

    // يُبقي فقط الحقول الموجودة فعلاً في الجدول، ويضيف التواريخ إن وُجدت
    public static function make(string $table, array $row): array
    {
        $cols = self::$columns[$table] ??= Schema::getColumnListing($table);

        foreach (['created_at', 'updated_at'] as $stamp) {
            if (in_array($stamp, $cols, true) && ! array_key_exists($stamp, $row)) {
                $row[$stamp] = now();
            }
        }

        return array_intersect_key($row, array_flip($cols));
    }

    public static function has(string $table, string $column): bool
    {
        $cols = self::$columns[$table] ??= Schema::getColumnListing($table);

        return in_array($column, $cols, true);
    }
}