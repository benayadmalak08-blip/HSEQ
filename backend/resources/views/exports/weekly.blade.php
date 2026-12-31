{{-- UC-18 / FR-53: التقرير الأسبوعي بأقسام نموذج MOG-HSEQ-Weekly — يُحوَّل إلى PDF بـ mPDF، باللغة المختارة --}}
@php
    $fmt = fn ($d) => $d ? implode('/', array_reverse(explode('-', substr((string) $d, 0, 10)))) : '—';
    $s = $r['auto']['statistics'];
    $sec = collect($r['schema']['sections'])->keyBy('no');
@endphp
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}" dir="{{ app()->getLocale() === 'ar' ? 'rtl' : 'ltr' }}">
<head>
<meta charset="utf-8">
<style>
    body { font-family: sans-serif; font-size: 10pt; color: #111; }
    h1 { font-size: 16pt; margin: 0 0 6px; }
    h2 { font-size: 11.5pt; margin: 0 0 6px; color: #7a5a1f; }
    h2 small { font-weight: normal; color: #777; font-size: 8.5pt; }
    h3 { font-size: 10pt; margin: 6px 0 4px; color: #444; }
    .head { border-bottom: 2px solid #b8893b; padding-bottom: 6px; margin-bottom: 12px; }
    .head td { border: none; padding: 2px 14px 2px 0; }
    .sec { margin-bottom: 10px; }
    .auto { background: #f1f1f1; padding: 6px; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 6px; }
    th, td { border: 1px solid #bbb; padding: 3px 5px; text-align: left; vertical-align: top; }
    th { background: #e7e6e6; }
    .n { text-align: center; width: 60px; }
    .b { font-weight: bold; }
    .cols td.col { border: none; padding: 0 6px 0 0; width: 33%; }
    .pre { margin: 0 0 6px; }
    [dir=rtl] th, [dir=rtl] td { text-align: right; }
    [dir=rtl] .head td { padding: 2px 0 2px 14px; }
    [dir=rtl] .cols td.col { padding: 0 0 0 6px; }
    .foot { margin-top: 14px; font-size: 8.5pt; color: #777; }
</style>
</head>
<body>

<div class="head">
    <h1>{{ __('report.w_title') }}</h1>
    <table>
        <tr><td><b>{{ __('report.report_no') }}:</b> {{ $r['reference_no'] }}</td><td><b>{{ __('report.field') }}:</b> {{ $r['site'] }} ({{ $r['site_code'] }})</td></tr>
        <tr><td><b>{{ __('report.week') }}:</b> {{ $r['week_no'] }}</td><td><b>{{ __('report.period') }}:</b> {{ $fmt($r['period_from']) }} – {{ $fmt($r['period_to']) }}</td></tr>
        <tr><td><b>{{ __('report.prepared_by') }}:</b> {{ $r['created_by'] ?? '—' }}</td><td><b>{{ __('report.status') }}:</b> {{ $stage }}</td></tr>
    </table>
</div>

{{-- 1. الإحصائيات (آلي) --}}
<div class="sec auto">
    <h2>1. {{ __('report.w1') }} <small>{{ __('report.automatic') }}</small></h2>
    <table class="cols"><tr>
        @foreach ([__('report.incidents') => 'incidents', __('report.accidents') => 'accidents', __('report.observations_t') => 'observations'] as $title => $key)
            <td class="col">
                <h3>{{ $title }}</h3>
                <table>
                    @foreach ($s[$key] as $x)
                        <tr><td>{{ $x['label'] }}</td><td class="n">{{ $x['value'] ?? '—' }}</td></tr>
                    @endforeach
                </table>
            </td>
        @endforeach
    </tr></table>
</div>

@foreach ([2, 3, 4, 5, 6, 7] as $no)
    @if ($no === 3)
        {{-- 3. البيئة (آلي) --}}
        <div class="sec auto">
            <h2>3. {{ __('report.w3') }} <small>{{ __('report.automatic') }}</small></h2>
            <table>
                @foreach ($r['auto']['environment'] as $x)
                    <tr><td>{{ $x['label'] }}</td><td class="n">{{ $x['value'] ?? '—' }}</td></tr>
                @endforeach
            </table>
        </div>
    @elseif ($sec->has($no))
        @php $m = $sec[$no]; $data = $r['manual'][$m['key']] ?? []; @endphp
        <div class="sec">
            <h2>{{ $no }}. {{ $m['title'] }}</h2>
            @foreach ($m['tables'] as $tb)
                @php $rows = $data[$tb['key']] ?? []; @endphp
                @if ($tb['title']) <h3>{{ $tb['title'] }}</h3> @endif
                <table>
                    <tr>
                        <th></th>
                        @foreach ($tb['cols'] as $c) <th class="n">{{ $c['label'] }}</th> @endforeach
                        @if ($tb['row_total']) <th class="n">{{ __('report.total') }}</th> @endif
                    </tr>
                    @foreach ($tb['rows'] as $row)
                        @php $v = $rows[$row['key']] ?? []; @endphp
                        <tr>
                            <td>{{ $row['label'] }}</td>
                            @foreach ($tb['cols'] as $c) <td class="n">{{ $v[$c['key']] ?? 0 }}</td> @endforeach
                            @if ($tb['row_total'])
                                <td class="n b">{{ collect($tb['cols'])->sum(fn ($c) => (float) ($v[$c['key']] ?? 0)) }}</td>
                            @endif
                        </tr>
                    @endforeach
                    @if ($tb['col_total'])
                        <tr class="b">
                            <td>{{ __('report.total') }}</td>
                            @foreach ($tb['cols'] as $c)
                                <td class="n">{{ collect($tb['rows'])->sum(fn ($row) => (float) ($rows[$row['key']][$c['key']] ?? 0)) }}</td>
                            @endforeach
                        </tr>
                    @endif
                </table>
            @endforeach
        </div>
    @endif
@endforeach

{{-- 8. المعدات خارج الخدمة --}}
<div class="sec">
    <h2>8. {{ __('report.w8') }}</h2>
    @if (count($r['equipment']) === 0)
        <p>—</p>
    @else
        <table>
            <tr><th>{{ __('report.description') }}</th><th>{{ __('report.date') }}</th><th>{{ __('report.remarks') }}</th></tr>
            @foreach ($r['equipment'] as $e)
                <tr><td>{{ $e['description'] }}</td><td>{{ $fmt($e['out_of_service_date']) }}</td><td>{{ $e['remarks'] }}</td></tr>
            @endforeach
        </table>
    @endif
</div>

{{-- 9. الأنشطة --}}
<div class="sec">
    <h2>9. {{ __('report.w9') }}</h2>
    @foreach ($r['schema']['activity_parts'] as $p)
        <h3>{{ $p['label'] }}</h3>
        <p class="pre">{!! nl2br(e($r['activities'][$p['key']] ?: '—')) !!}</p>
    @endforeach
</div>

{{-- 10. ملخص الحوادث (آلي) --}}
<div class="sec auto">
    <h2>10. {{ __('report.w10') }} <small>{{ __('report.automatic') }}</small></h2>
    @if (count($r['auto']['incidents_brief']) === 0)
        <p>—</p>
    @else
        <table>
            <tr><th>{{ __('report.no') }}</th><th>{{ __('report.type') }}</th><th>{{ __('report.date') }}</th><th>{{ __('report.title') }}</th><th>{{ __('report.description') }}</th></tr>
            @foreach ($r['auto']['incidents_brief'] as $b)
                <tr>
                    <td>{{ $b['reference_no'] }}</td><td>{{ $b['type'] }}</td>
                    <td>{{ $fmt($b['date']) }} {{ $b['time'] }}</td><td>{{ $b['title'] }}</td><td>{{ $b['description'] }}</td>
                </tr>
            @endforeach
        </table>
    @endif
</div>

<div class="foot">{{ __('report.exported', ['at' => now('Africa/Tripoli')->format('d/m/Y H:i')]) }}</div>
</body>
</html>