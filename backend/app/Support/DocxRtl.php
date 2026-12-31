<?php

namespace App\Support;

use ZipArchive;

/**
 * يقلب ملف Word للعربي (من اليمين لليسار) بعد ما يكتبه PhpWord:
 * يزيد <w:bidi/> لكل فقرة و <w:bidiVisual/> لكل جدول في word/document.xml.
 * يشتغل بس لما اللغة عربي، والنص نفسه ما يتغيّرش. الإنجليزي يقعد كما هو.
 */
class DocxRtl
{
    /** عناصر تجي بعد bidi داخل pPr (ترتيب مخطط Word) */
    private const AFTER_BIDI = 'adjustRightInd|snapToGrid|spacing|ind|contextualSpacing|mirrorIndents|suppressOverlap|jc|textDirection|textAlignment|textboxTightWrap|outlineLvl|divId|cnfStyle|rPr|sectPr|pPrChange';

    public static function apply(string $path): void
    {
        if (app()->getLocale() !== 'ar') {
            return;
        }
        $zip = new ZipArchive;
        if ($zip->open($path) !== true) {
            return;
        }
        $xml = $zip->getFromName('word/document.xml');
        if ($xml === false) {
            $zip->close();

            return;
        }

        // فقرة بدون pPr ← نزيدلها واحدة
        $xml = preg_replace('/<w:p>(?!<w:pPr)/', '<w:p><w:pPr><w:bidi/></w:pPr>', $xml);
        $xml = preg_replace('/<w:p (?![^>]*\/>)([^>]*)>(?!<w:pPr)/', '<w:p $1><w:pPr><w:bidi/></w:pPr>', $xml);

        // فقرة فيها pPr ← bidi في مكانه الصحيح
        $xml = preg_replace_callback('/<w:pPr>(.*?)<\/w:pPr>/s', function ($m) {
            $in = $m[1];
            if (str_contains($in, '<w:bidi')) {
                return $m[0];
            }
            if (preg_match('/<w:(?:'.self::AFTER_BIDI.')[\s>\/]/', $in, $hit, PREG_OFFSET_CAPTURE)) {
                $at = $hit[0][1];
                $in = substr($in, 0, $at).'<w:bidi/>'.substr($in, $at);
            } else {
                $in .= '<w:bidi/>';
            }

            return '<w:pPr>'.$in.'</w:pPr>';
        }, $xml);
        $xml = preg_replace('/<w:pPr\/>/', '<w:pPr><w:bidi/></w:pPr>', $xml);

        // الجداول: الأعمدة من اليمين (bidiVisual بعد tblStyle لو موجود)
        $xml = preg_replace_callback('/<w:tblPr>(.*?)<\/w:tblPr>/s', function ($m) {
            $in = $m[1];
            if (str_contains($in, '<w:bidiVisual')) {
                return $m[0];
            }
            if (preg_match('/^(<w:tblStyle[^>]*\/>)/', $in, $s)) {
                return '<w:tblPr>'.$s[1].'<w:bidiVisual/>'.substr($in, strlen($s[1])).'</w:tblPr>';
            }

            return '<w:tblPr><w:bidiVisual/>'.$in.'</w:tblPr>';
        }, $xml);
        $xml = preg_replace('/<w:tbl>(?!<w:tblPr)/', '<w:tbl><w:tblPr><w:bidiVisual/></w:tblPr>', $xml);

        $zip->addFromString('word/document.xml', $xml);
        $zip->close();
    }
}