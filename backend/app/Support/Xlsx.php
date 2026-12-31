<?php

namespace App\Support;

use PhpOffice\PhpSpreadsheet\Cell\Coordinate;
use PhpOffice\PhpSpreadsheet\Cell\DataType;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Style\Alignment;
use PhpOffice\PhpSpreadsheet\Style\Fill;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx as XlsxWriter;

/**
 * تصدير جدول إلى ملف Excel (.xlsx) بمكتبة PhpSpreadsheet.
 * ورقة وحدة، صف عناوين عريض وثابت وعليه فلتر، والاتجاه من اليمين لليسار بالعربي.
 * يُستخدم لتصدير سجل البلاغات (FR-90) والأرقام الشهرية لاحقًا.
 */
class Xlsx
{
    /**
     * يكتب الملف في مسار مؤقت ويرجّع المسار.
     *
     * @param  array<int, string>  $headers  عناوين الأعمدة
     * @param  iterable<array<int, mixed>>  $rows  الصفوف بنفس ترتيب العناوين
     */
    public static function write(string $sheetName, array $headers, iterable $rows, bool $rtl = false): string
    {
        $book = new Spreadsheet;
        $sheet = $book->getActiveSheet();
        $sheet->setTitle(mb_substr(preg_replace('/[\\\\\/?*\[\]:]/u', ' ', $sheetName), 0, 31));
        $sheet->setRightToLeft($rtl);

        $all = array_merge([$headers], is_array($rows) ? $rows : iterator_to_array($rows, false));
        $widths = [];

        foreach ($all as $r => $row) {
            foreach (array_values($row) as $c => $v) {
                if ($v === null || $v === '') {
                    continue;
                }
                $ref = Coordinate::stringFromColumnIndex($c + 1).($r + 1);

                // الأرقام أرقام، وأي نص يتكتب نص (حتى لو بدا بـ «=» ما يولّيش معادلة)
                if (is_int($v) || is_float($v)) {
                    $sheet->setCellValue($ref, $v);
                } else {
                    $sheet->setCellValueExplicit($ref, (string) $v, DataType::TYPE_STRING);
                }
                $widths[$c] = max($widths[$c] ?? 0, mb_strlen((string) $v));
            }
        }

        // عرض الأعمدة: حسب أطول قيمة (بحد أدنى وأقصى)
        foreach (array_keys($headers) as $c) {
            $sheet->getColumnDimension(Coordinate::stringFromColumnIndex($c + 1))
                ->setWidth(min(max(($widths[$c] ?? 0) + 2, 8), 60));
        }

        $lastCol = Coordinate::stringFromColumnIndex(max(count($headers), 1));
        $lastRow = count($all);

        // صف العناوين: عريض، رمادي، ثابت فوق، وعليه فلتر
        $head = $sheet->getStyle("A1:{$lastCol}1");
        $head->getFont()->setBold(true);
        $head->getFill()->setFillType(Fill::FILL_SOLID)->getStartColor()->setARGB('FFE7E6E6');
        $head->getAlignment()->setVertical(Alignment::VERTICAL_CENTER);

        if ($lastRow > 1) {
            $sheet->getStyle("A2:{$lastCol}{$lastRow}")->getAlignment()
                ->setVertical(Alignment::VERTICAL_TOP)->setWrapText(true);
        }

        $sheet->freezePane('A2');
        $sheet->setAutoFilter("A1:{$lastCol}{$lastRow}");

        $path = tempnam(sys_get_temp_dir(), 'xlsx');
        (new XlsxWriter($book))->save($path);
        $book->disconnectWorksheets();

        return $path;
    }
}