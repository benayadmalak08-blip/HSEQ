{{-- UC-18 / FR-53: التقرير الشهري ببنود ملف Site HSE Monthly Figures — يُحوَّل إلى PDF بـ mPDF، باللغة المختارة --}}
@php
    $fmt = fn ($d) => $d ? implode('/', array_reverse(explode('-', substr((string) $d, 0, 10)))) : '—';
    $sources = __('report.src');
    $num = fn ($v) => $v === null ? '—' : (is_float($v) || is_numeric($v) ? rtrim(rtrim(number_format((float) $v, 2, '.', ','), '0'), '.') : $v);
@endphp
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}" dir="{{ app()->getLocale() === 'ar' ? 'rtl' : 'ltr' }}">
<head>
<meta charset="utf-8">
<style>
    body { font-family: sans-serif; font-size: 10pt; color: #111; }
    h1 { font-size: 16pt; margin: 0 0 6px; }
    h2 { font-size: 11.5pt; margin: 10px 0 6px; color: #7a5a1f; }
    .head { border-bottom: 2px solid #b8893b; padding-bottom: 6px; margin-bottom: 12px; }
    .head td { border: none; padding: 2px 14px 2px 0; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 6px; }
    th, td { border: 1px solid #bbb; padding: 3px 5px; text-align: left; vertical-align: top; }
    th { background: #e7e6e6; }
    .grp td { background: #f6efe2; font-weight: bold; color: #7a5a1f; }
    .n { text-align: center; width: 90px; }
    .src { text-align: center; width: 80px; color: #666; font-size: 8.5pt; }
    .auto td.n { background: #f1f1f1; }
    [dir=rtl] th, [dir=rtl] td { text-align: right; }
    [dir=rtl] .head td { padding: 2px 0 2px 14px; }
    .foot { margin-top: 14px; font-size: 8.5pt; color: #777; }
</style>
</head>
<body>

<div class="head">
    <h1>{{ __('report.m_title') }}</h1>
    <table>
        <tr><td><b>{{ __('report.report_no') }}:</b> {{ $r['reference_no'] }}</td><td><b>{{ __('report.field') }}:</b> {{ $r['site'] }} ({{ $r['site_code'] }})</td></tr>
        <tr><td><b>{{ __('report.month') }}:</b> {{ $r['month'] }}</td><td><b>{{ __('report.due_date') }}:</b> {{ $fmt($r['due_date']) }}</td></tr>
        <tr><td><b>{{ __('report.prepared_by') }}:</b> {{ $r['created_by'] ?? '—' }}</td><td><b>{{ __('report.status') }}:</b> {{ $stage }}</td></tr>
    </table>
</div>

<h2>1. {{ __('report.f1') }}</h2>
<p dir="auto">{!! nl2br(e($r['activities_summary'] ?: '—')) !!}</p>

<h2>2. {{ __('report.f2') }}</h2>
<p dir="auto">{!! nl2br(e($r['pending_issues'] ?: '—')) !!}</p>

<h2>3. {{ __('report.f3') }}</h2>
<table>
    <tr><th>{{ __('report.item') }}</th><th class="n">{{ __('report.value') }}</th><th class="src">{{ __('report.source') }}</th></tr>
    @foreach ($r['schema'] as $sec)
        <tr class="grp"><td colspan="3">{{ $sec['title'] }}</td></tr>
        @foreach ($sec['rows'] as $row)
            @php $key = $sec['key'].'.'.$row['key']; @endphp
            <tr class="{{ $row['source'] !== 'M' ? 'auto' : '' }}">
                <td>{{ $row['label'] }}</td>
                <td class="n">{{ $num($r['values'][$key] ?? null) }}</td>
                <td class="src">{{ $sources[$row['source']] ?? $row['source'] }}</td>
            </tr>
        @endforeach
    @endforeach
</table>

@if (count((array) $r['flag_reasons']) > 0)
    <h2>{{ __('report.flag_notes') }}</h2>
    <table>
        @foreach ((array) $r['flag_reasons'] as $key => $reason)
            <tr><td>{{ $key }}</td><td>{{ $reason }}</td></tr>
        @endforeach
    </table>
@endif

<h2>4. {{ __('report.f4') }}</h2>
@if (count($r['brief']) === 0)
    <p>—</p>
@else
    <table>
        <tr><th>{{ __('report.no') }}</th><th>{{ __('report.type') }}</th><th>{{ __('report.date') }}</th><th>{{ __('report.title') }}</th><th>{{ __('report.description') }}</th></tr>
        @foreach ($r['brief'] as $b)
            <tr>
                <td>{{ $b['reference_no'] }}</td><td>{{ $b['type'] }}</td>
                <td>{{ $fmt($b['date']) }} {{ $b['time'] }}</td><td>{{ $b['title'] }}</td><td>{{ $b['description'] }}</td>
            </tr>
        @endforeach
    </table>
@endif

<div class="foot">{{ __('report.sources_note') }} — {{ __('report.exported', ['at' => now('Africa/Tripoli')->format('d/m/Y H:i')]) }}</div>
</body>
</html>