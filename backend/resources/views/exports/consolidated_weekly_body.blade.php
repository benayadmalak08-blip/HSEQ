{{-- التقرير الأسبوعي المجمّع (MOG-HSEQ-Weekly) — نفس الجسم للـ PDF (mPDF) وللـ Word (PhpWord Html)
     اللغة حسب app()->getLocale(): العناوين من lang/{ar,en}/report.php، وأسماء البنود مترجمة من الكنترولر (Label::deep)
     HTML بسيط بس: h1–h3، p، b، table/tr/th/td، ul/li — باش PhpWord يقراه --}}
@php
    $a = $r['auto'];
    $m = $r['manual'];
    $s = $a['statistics'];
    $fmt = fn ($d) => $d ? implode('/', array_reverse(explode('-', substr((string) $d, 0, 10)))) : '—';
    $nilTxt = __('report.nil');
    $nil = fn ($v) => ((int) $v) > 0 ? str_pad((string) $v, 2, '0', STR_PAD_LEFT) : $nilTxt;
    $lines = fn ($t) => array_values(array_filter(array_map('trim', explode("\n", (string) $t)), fn ($l) => $l !== ''));
@endphp

<h1>{{ __('report.cw_title') }}</h1>
<table>
    <tr><td><b>{{ __('report.report_no') }}:</b> {{ $r['reference_no'] }}</td><td><b>{{ __('report.week') }}:</b> {{ $r['week'] }}</td></tr>
    <tr><td><b>{{ __('report.period') }}:</b> {{ $fmt($r['from']) }} – {{ $fmt($r['to']) }}</td><td><b>{{ __('report.status') }}:</b> {{ __('report.stage.'.$r['stage']) }}</td></tr>
    <tr><td><b>{{ __('report.fields_in') }}:</b> {{ count($a['included']) }} / {{ $a['sites_total'] }}</td><td><b>{{ __('report.approved_at') }}:</b> {{ $r['approved_at'] ? $fmt($r['approved_at']) : '—' }}</td></tr>
</table>
@if (count($a['missing']) && $r['stage'] !== 'Closed')
<p><b>{{ __('report.not_included') }}:</b> {{ collect($a['missing'])->pluck('name')->implode('، ') }}</p>
@endif

<h2>1) {{ __('report.s1') }}</h2>
<h3>1.1 {{ __('report.s1_1') }}</h3>
<table>
    <tr><th>{{ __('report.incidents') }}</th><th></th><th>{{ __('report.accidents') }}</th><th></th><th>{{ __('report.observations') }}</th><th></th></tr>
    @php $rows = max(count($s['incidents']), count($s['accidents']), count($s['observations'])); @endphp
    @for ($i = 0; $i < $rows; $i++)
    <tr>
        @foreach (['incidents', 'accidents', 'observations'] as $g)
            @if (isset($s[$g][$i]))
                <td>{{ $s[$g][$i]['label'] }}</td><td>{{ $nil($s[$g][$i]['value']) }}</td>
            @else
                <td></td><td></td>
            @endif
        @endforeach
    </tr>
    @endfor
</table>
<p><b>{{ __('report.days_since_lti') }}:</b> {{ $s['days_since_lti'] ?? '—' }} &#160;&#160; <b>{{ __('report.last_lti') }}:</b> {{ $s['last_lti'] ? $fmt($s['last_lti']) : $nilTxt }} &#160;&#160; <b>{{ __('report.lti_year', ['year' => substr($r['to'], 0, 4)]) }}:</b> {{ $s['lti_year'] }}</p>

<h3>1.2 {{ __('report.s1_2') }}</h3>
@php $ht = $a['health'][0]; @endphp
<table>
    <tr><th></th>@foreach ($ht['cols'] as $l)<th>{{ $l }}</th>@endforeach<th>{{ __('report.total') }}</th></tr>
    @foreach ($ht['rows'] as $row)
    <tr><td>{{ $row['label'] }}</td>@foreach ($ht['cols'] as $k => $_)<td>{{ $row['values'][$k] }}</td>@endforeach<td><b>{{ $row['total'] }}</b></td></tr>
    @endforeach
</table>

<h3>1.3 {{ __('report.s1_3') }}</h3>
<table>
    <tr>@foreach ($a['environment'] as $e)<th>{{ $e['label'] }}</th>@endforeach</tr>
    <tr>@foreach ($a['environment'] as $e)<td>{{ $e['value'] ?? '—' }}</td>@endforeach</tr>
</table>

<h3>1.4 {{ __('report.s1_4') }}</h3>
<table>
    <tr>@foreach ($a['drills'][0]['rows'] as $d)<th>{{ $d['label'] }}</th>@endforeach</tr>
    <tr>@foreach ($a['drills'][0]['rows'] as $d)<td>{{ $d['total'] }}</td>@endforeach</tr>
</table>

<h3>1.5 {{ __('report.s1_5') }}</h3>
@if (count($a['training']))
<table>
    <tr><th>{{ __('report.site') }}</th><th>{{ \App\Support\Label::t('Safety') }}</th><th>{{ \App\Support\Label::t('Environment') }}</th><th>{{ \App\Support\Label::t('Health') }}</th></tr>
    @foreach ($a['training'] as $t)
    <tr><td>{{ $t['site'] }}</td>@foreach (['safety', 'environment', 'health'] as $d)<td>{{ $t[$d]['attendees'] }}P / {{ $t[$d]['hours'] }}H</td>@endforeach</tr>
    @endforeach
</table>
@else
<p>{{ $nilTxt }}</p>
@endif

<h2>2) {{ __('report.s2') }}</h2>
@if (count($a['audits']['audits']))
<table>
    <tr><th>{{ __('report.ref') }}</th><th>{{ __('report.site') }}</th><th>{{ __('report.type') }}</th><th>{{ __('report.topic') }}</th><th>{{ __('report.date') }}</th><th>{{ __('report.nc') }}</th></tr>
    @foreach ($a['audits']['audits'] as $x)
    <tr><td>{{ $x['reference_no'] }}</td><td>{{ $x['site'] }}</td><td>{{ $x['type'] }}</td><td>{{ $x['topic'] }}</td><td>{{ $fmt($x['audit_date']) }}</td><td>{{ $x['nonconformities'] }}</td></tr>
    @endforeach
</table>
@else
<p>{{ $nilTxt }}</p>
@endif
@if (count($lines($m['audit_notes'])))
<ul>@foreach ($lines($m['audit_notes']) as $l)<li>{{ $l }}</li>@endforeach</ul>
@endif

<h2>3) {{ __('report.s3') }}</h2>
<table>
    <tr>@foreach ($a['certificates'][0]['rows'] as $c)<th>{{ $c['label'] }}</th>@endforeach</tr>
    <tr>@foreach ($a['certificates'][0]['rows'] as $c)<td>{{ $c['total'] }}</td>@endforeach</tr>
</table>

@foreach ($a['sites'] as $site)
<h2>{{ $site['no'] }}) {{ $site['site'] }}</h2>
@if (! $site['included'])
<p>{{ __('report.site_missing') }}</p>
@elseif (! count($site['parts']))
<p>{{ $nilTxt }}</p>
@else
    @foreach ($site['parts'] as $p)
    <h3>{{ $p['label'] }}</h3>
    <ul>@foreach ($lines($p['text']) as $l)<li>{{ $l }}</li>@endforeach</ul>
    @endforeach
@endif
@endforeach

@foreach ([10 => ['s10', 'tripoli_activities'], 11 => ['s11', 'benghazi_activities']] as $no => [$title, $key])
<h2>{{ $no }}) {{ __('report.'.$title) }}</h2>
@if (count($lines($m[$key])))
<ul>@foreach ($lines($m[$key]) as $l)<li>{{ $l }}</li>@endforeach</ul>
@else
<p>{{ $nilTxt }}</p>
@endif
@endforeach

<h2>12) {{ __('report.s12') }}</h2>
<h3>{{ __('report.ncs') }}</h3>
@if (count($a['nonconformities']))
<ul>@foreach ($a['nonconformities'] as $n)<li>{{ $n['reference_no'] }} · {{ $n['site'] }} · {{ $n['title'] }}</li>@endforeach</ul>
@else
<p>{{ $nilTxt }}</p>
@endif
<h3>{{ __('report.quality_acts') }}</h3>
@if (count($lines($m['quality_activities'])))
<ul>@foreach ($lines($m['quality_activities']) as $l)<li>{{ $l }}</li>@endforeach</ul>
@else
<p>{{ $nilTxt }}</p>
@endif

<h2>13) {{ __('report.s13') }}</h2>
@if (count($lines($m['environment'])))
<ul>@foreach ($lines($m['environment']) as $l)<li>{{ $l }}</li>@endforeach</ul>
@else
<p>{{ $nilTxt }}</p>
@endif

<h2>14) {{ __('report.s14') }}</h2>
@if (count($a['incidents']))
    @foreach ($a['incidents'] as $g)
    <h3>{{ $g['site'] }}</h3>
    <ul>@foreach ($g['items'] as $x)<li>{{ __('report.on') }} {{ $fmt($x['date']) }}{{ ! empty($x['time']) ? ' '.$x['time'] : '' }} — <b>{{ $x['title'] }}</b>{{ ! empty($x['description']) ? ': '.$x['description'] : '' }}</li>@endforeach</ul>
    @endforeach
@else
<p>{{ $nilTxt }}</p>
@endif

@if ($r['late_reason'])
<p><b>{{ __('report.late_reason') }}:</b> {{ $r['late_reason'] }}</p>
@endif
<p>{{ __('report.generated') }} — {{ now()->format('d/m/Y H:i') }}</p>