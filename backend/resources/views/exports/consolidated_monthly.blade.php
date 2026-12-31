{{-- التقرير الأسبوعي المجمّع — غلاف PDF (mPDF) حوالين نفس جسم الـ Word --}}
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}" dir="{{ app()->getLocale() === 'ar' ? 'rtl' : 'ltr' }}">
<head>
<meta charset="utf-8">
<style>
    body { font-family: sans-serif; font-size: 9.5pt; color: #111; }
    h1 { font-size: 16pt; margin: 0 0 6px; border-bottom: 2px solid #b8893b; padding-bottom: 4px; }
    h2 { font-size: 11.5pt; margin: 12px 0 5px; color: #7a5a1f; }
    h3 { font-size: 9.5pt; margin: 6px 0 3px; color: #444; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 6px; }
    th, td { border: 1px solid #bbb; padding: 3px 5px; text-align: left; vertical-align: top; }
    th { background: #e7e6e6; font-size: 8.5pt; }
    ul { margin: 0 0 6px; padding-left: 16px; padding-right: 16px; }
    p { margin: 0 0 6px; }
    [dir=rtl] th, [dir=rtl] td { text-align: right; }
</style>
</head>
<body>
@include('exports.consolidated_monthly_body')
</body>
</html>