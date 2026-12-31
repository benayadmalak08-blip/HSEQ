{{-- التقرير الشهري المجمّع (HSEQ-MR) — نفس الجسم للـ PDF (mPDF) وللـ Word (PhpWord Html)، باللغة المختارة --}}
@php
    $a = $r['auto'];
    $fmt = fn ($d) => $d ? implode('/', array_reverse(explode('-', substr((string) $d, 0, 10)))) : '—';
    $pad = fn ($v) => str_pad((string) (int) $v, 2, '0', STR_PAD_LEFT);
    $lines = fn ($t) => array_values(array_filter(array_map('trim', explode("\n", (string) $t)), fn ($l) => $l !== ''));
    $nilTxt = __('report.nil');
    $monthName = \Carbon\CarbonImmutable::parse($r['month'].'-01')->locale(app()->getLocale())->translatedFormat('F Y');
@endphp

<h1>{{ __('report.cm_title') }} — {{ $monthName }}</h1>
<table>
    <tr><td><b>{{ __('report.report_no') }}:</b> {{ $r['reference_no'] }}</td><td><b>{{ __('report.status') }}:</b> {{ __('report.stage.'.$r['stage']) }}</td></tr>
    <tr><td><b>{{ __('report.fields_in') }}:</b> {{ count($a['included']) }} / {{ $a['sites_total'] }}</td><td><b>{{ __('report.approved_at') }}:</b> {{ $r['approved_at'] ? $fmt($r['approved_at']) : '—' }}</td></tr>
</table>
@if (count($a['missing']) && $r['stage'] !== 'Closed')
<p><b>{{ __('report.not_included') }}:</b> {{ collect($a['missing'])->pluck('name')->implode('، ') }}</p>
@endif

<h2>1) {{ __('report.m1') }}</h2>
@foreach ($r['areas'] as $ar)
<h3>{{ $ar['area'] }}</h3>
@if (count($lines($ar['text'])))
<ul>@foreach ($lines($ar['text']) as $l)<li>{{ $l }}</li>@endforeach</ul>
@else
<p>{{ $nilTxt }}</p>
@endif
@endforeach

<h2>2) {{ __('report.m2') }}</h2>
@foreach ($a['incidents'] as $g)
<h3>{{ $g['area'] }}</h3>
<p>{{ __('report.m_counts', ['i' => $pad($g['incidents']), 'l' => $pad($g['leaks']), 's' => $pad($g['shutdown'])]) }}</p>
@if (count($g['items']))
<ul>@foreach ($g['items'] as $x)<li>{{ __('report.on') }} {{ $fmt($x['date']) }}{{ ! empty($x['time']) ? ' '.$x['time'] : '' }} — <b>{{ $x['title'] }}</b>{{ ! empty($x['description']) ? ': '.$x['description'] : '' }}</li>@endforeach</ul>
@endif
@endforeach

<h2>3) {{ __('report.m3') }}</h2>
<table>
    <tr><th>{{ __('report.location') }}</th><th>{{ __('report.permits') }}</th></tr>
    @foreach ($a['figures'] as $f)
    <tr><td>{{ $f['area'] }}</td><td>{{ $f['included'] ? $pad($f['permits']) : '—' }}</td></tr>
    @endforeach
    <tr><td><b>{{ __('report.total') }}</b></td><td><b>{{ $a['totals']['permits'] }}</b></td></tr>
</table>

<h2>4) {{ __('report.m4') }}</h2>
<table>
    <tr><th>{{ __('report.location') }}</th><th>{{ __('report.meetings') }}</th><th>{{ __('report.training') }}</th></tr>
    @foreach ($a['figures'] as $f)
    <tr><td>{{ $f['area'] }}</td><td>{{ $f['included'] ? $pad($f['meetings']) : '—' }}</td><td>{{ $f['included'] ? $f['training'] : '—' }}</td></tr>
    @endforeach
    <tr><td><b>{{ __('report.total') }}</b></td><td><b>{{ $a['totals']['meetings'] }}</b></td><td><b>{{ $a['totals']['training'] }}</b></td></tr>
</table>

@if ($r['late_reason'])
<p><b>{{ __('report.late_reason') }}:</b> {{ $r['late_reason'] }}</p>
@endif
<p>{{ __('report.generated') }} — {{ now()->format('d/m/Y H:i') }}</p>