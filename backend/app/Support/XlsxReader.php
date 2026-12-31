<?php

namespace App\Support;

use RuntimeException;
use SimpleXMLElement;
use ZipArchive;

/**
 * يقرا ملف Excel (.xlsx) بدون مكتبات: الملف أصلًا ZIP فيه XML.
 * يرجّع كل ورقة كصفوف، وكل صف مصفوفة [رقم العمود (من 0) => القيمة كنص].
 * التواريخ والأوقات تجي أرقام Excel كما هي (رقم تسلسلي)، و CaseImport يحوّلها.
 * ‎.xls القديم و ‎.xlsb ما يتقراوش (مش ZIP/XML) ← RuntimeException.
 */
class XlsxReader
{
    /** @return array<string, array<int, array<int, string>>> اسم الورقة => صفوفها (رقم الصف من 1) */
    public static function sheets(string $path): array
    {
        $zip = new ZipArchive;
        if ($zip->open($path) !== true) {
            throw new RuntimeException('not_xlsx');
        }

        try {
            $book = self::xml($zip, 'xl/workbook.xml');
            $rels = self::xml($zip, 'xl/_rels/workbook.xml.rels');
            if (! $book || ! $rels) {
                throw new RuntimeException('not_xlsx');
            }

            $targets = [];
            foreach ($rels->Relationship as $r) {
                $t = ltrim((string) $r['Target'], '/');
                $targets[(string) $r['Id']] = str_starts_with($t, 'xl/') ? $t : 'xl/'.$t;
            }

            $strings = self::sharedStrings($zip);
            $out = [];
            foreach ($book->sheets->sheet as $s) {
                $rid = (string) $s->attributes('http://schemas.openxmlformats.org/officeDocument/2006/relationships')['id'];
                $sheet = isset($targets[$rid]) ? self::xml($zip, $targets[$rid]) : null;
                if ($sheet) {
                    $out[(string) $s['name']] = self::rows($sheet, $strings);
                }
            }

            return $out;
        } finally {
            $zip->close();
        }
    }

    private static function xml(ZipArchive $zip, string $name): ?SimpleXMLElement
    {
        $raw = $zip->getFromName($name);
        if ($raw === false) {
            return null;
        }
        $xml = simplexml_load_string($raw, SimpleXMLElement::class, LIBXML_NONET | LIBXML_COMPACT);

        return $xml ?: null;
    }

    /** النصوص المشتركة (أغلب النصوص في الخلايا تجي من هنا) */
    private static function sharedStrings(ZipArchive $zip): array
    {
        $xml = self::xml($zip, 'xl/sharedStrings.xml');
        if (! $xml) {
            return [];
        }
        $list = [];
        foreach ($xml->si as $si) {
            $list[] = self::text($si);
        }

        return $list;
    }

    /** نص عنصر <si> أو <is>: إما <t> مباشر أو قطع منسّقة <r><t> */
    private static function text(SimpleXMLElement $node): string
    {
        if (isset($node->t)) {
            return (string) $node->t;
        }
        $s = '';
        foreach ($node->r as $run) {
            $s .= (string) $run->t;
        }

        return $s;
    }

    private static function rows(SimpleXMLElement $sheet, array $strings): array
    {
        $rows = [];
        if (! isset($sheet->sheetData)) {
            return $rows;
        }
        foreach ($sheet->sheetData->row as $row) {
            $r = (int) $row['r'];
            $cells = [];
            foreach ($row->c as $c) {
                $col = self::colIndex((string) $c['r']);
                $type = (string) $c['t'];
                $v = match ($type) {
                    's'         => $strings[(int) $c->v] ?? '',
                    'inlineStr' => isset($c->is) ? self::text($c->is) : '',
                    'b'         => ((string) $c->v) === '1' ? 'TRUE' : 'FALSE',
                    default     => (string) $c->v,   // n و str و e
                };
                if ($v !== '') {
                    $cells[$col] = $v;
                }
            }
            if ($cells) {
                $rows[$r] = $cells;
            }
        }

        return $rows;
    }

    /** "AB12" ← 27 (من 0) */
    private static function colIndex(string $ref): int
    {
        $letters = preg_replace('/\d+/', '', strtoupper($ref));
        $n = 0;
        foreach (str_split($letters) as $ch) {
            $n = $n * 26 + (ord($ch) - 64);
        }

        return $n - 1;
    }
}