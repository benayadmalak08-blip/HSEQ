import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import ExportLangModal from '../../components/ExportLangModal'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'
import './Weekly.css'
import './Figures.css'

// UC-37 / FR-65 إلى FR-68: الأرقام الشهرية — للقراءة فقط
// جدول بنود ملف Site HSE Monthly Figures: عمود لكل حقل اعتُمد تقريره وعمود للمجموع،
// لشهر محدد أو من بداية السنة، أو حقل واحد عبر أشهر السنة، مع تصفية المجال.
// وفيها: حالة التقرير لكل حقل، وأهم المؤشرات مع التغيّر، ورسم لأي بند، وتنبيه المجموع الجزئي، وتصدير Excel.

const MODES = ['month', 'ytd', 'site']
const DOMAINS = ['', 'general', 'safety', 'health', 'environment']
const COLORS = ['#5aa0e6', '#4fa06e', '#cf9d4e', '#c06fd0', '#e8893a', '#46b8b0', '#d9536f']

const lastMonth = () => {
  const d = new Date()
  d.setDate(1)
  d.setMonth(d.getMonth() - 1)
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`
}
const num = (v) => (v === null || v === undefined ? '—' : Number(v).toLocaleString('en-US', { maximumFractionDigits: 2 }))
const ym = (m) => (m ? `${m.slice(5, 7)}/${m.slice(0, 4)}` : '—')

export default function Figures() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [mode, setMode] = useState('month')
  const [month, setMonth] = useState(lastMonth)
  const [site, setSite] = useState('')
  const [domain, setDomain] = useState('')
  const [res, setRes] = useState({ key: null, data: null })
  const [chartKey, setChartKey] = useState('worked_hours.total')
  const [busy, setBusy] = useState(false)
    const [pickLang, setPickLang] = useState(false)   // نافذة لغة الملف
  const [error, setError] = useState('')

  const params = { mode, month, ...(mode === 'site' && site && { site }), ...(domain && { domain }) }
  const key = JSON.stringify(params)
  const data = res.key === key ? res.data : null

  useEffect(() => {
    api.get('/hq/figures', { params: JSON.parse(key) })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key])

  const shown = res.data || null

  // FR-68: تصدير نفس الجدول
   const exportXlsx = async (lang) => {
    setPickLang(false)
    setBusy(true)
    setError('')
    try {
      const r = await api.get('/hq/figures/export', { params: { ...params, lang }, responseType: 'blob' })
      const url = URL.createObjectURL(r.data)
      const a = document.createElement('a')
      a.href = url
      a.download = `HSEQ-Monthly-Figures-${shown?.file || month}.xlsx`
      document.body.appendChild(a)
      a.click()
      a.remove()
      URL.revokeObjectURL(url)
    } catch (e) {
      let msg = t('hq.load_error')
      try { msg = JSON.parse(await e.response.data.text()).message || msg } catch { /* يقعد الافتراضي */ }
      setError(msg)
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.fg.title')}</h1>
          <p className="dash-sub">{t('hq.fg.sub')}</p>
        </div>
        <button className="ca-btn ca-main" disabled={busy || !shown || shown.columns.length === 0} onClick={() => setPickLang(true)}>
          {busy ? t('hq.registry.exporting') : t('hq.registry.export')}
        </button>
      </div>
      {error && <div className="ov-error rg-msg">{error}</div>}
      {pickLang && <ExportLangModal format="Excel" onPick={exportXlsx} onClose={() => setPickLang(false)} />}
      {/* الاختيار: العرض، والشهر، والحقل، والمجال */}
      <section className="card fg-bar">
        <div className="fg-field">
          <span className="fg-lbl">{t('hq.fg.view')}</span>
          <div className="ov-seg" role="group" aria-label={t('hq.fg.view')}>
            {MODES.map((m) => (
              <button key={m} className={mode === m ? 'on' : ''} aria-pressed={mode === m} onClick={() => setMode(m)}>{t(`hq.fg.mode.${m}`)}</button>
            ))}
          </div>
        </div>
        <div className="fg-field">
          <span className="fg-lbl">{t('hq.mo.month')}</span>
          <input type="month" className="ib-select" value={month} max={lastMonth()} onChange={(e) => e.target.value && setMonth(e.target.value)} aria-label={t('hq.mo.month')} />
        </div>
        {mode === 'site' && (
          <div className="fg-field">
            <span className="fg-lbl">{t('hq.col.site')}</span>
            <select className="ib-select" value={site || shown?.site || ''} onChange={(e) => setSite(e.target.value)} aria-label={t('hq.col.site')}>
              {(shown?.sites || []).map((x) => <option key={x.code} value={x.code}>{x.name}</option>)}
            </select>
          </div>
        )}
        <div className="fg-field">
          <span className="fg-lbl">{t('hq.f.domain')}</span>
          <div className="ov-seg" role="group" aria-label={t('hq.f.domain')}>
            {DOMAINS.map((d) => (
              <button key={d || 'all'} className={domain === d ? 'on' : ''} aria-pressed={domain === d} onClick={() => setDomain(d)}>
                {d ? t(`hq.fg.domain.${d}`) : t('hq.kind.all')}
              </button>
            ))}
          </div>
        </div>
      </section>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}
      {!shown && data === null && <div className="ov-muted">{t('hq.loading')}</div>}

      {shown && (
        <div className={data === null ? 'ib-loading' : ''}>
          {/* حالة التقرير الشهري لكل حقل والتزامه بالموعد */}
          <section className="card fg-status">
            <h2 className="fg-h">{t('hq.fg.status', { m: ym(shown.month) })}</h2>
            <div className="fg-pills">
              {shown.status.map((x) => (
                <button key={x.code} className={`fg-pill ${x.id ? 'go' : ''}`} disabled={!x.id}
                  onClick={() => x.id && navigate(`/monthly-reports/${x.id}`)}>
                  <i className={`wk-dot wk-${x.status}`} />
                  <b>{x.name}</b>
                  <span className={`fg-pill-st wk-${x.status}`}>{x.status === 'in_stage' ? t(`hq.stage.${x.stage}`) : t(`hq.wk.st.${x.status}`)}</span>
                  {x.on_time === false && <small className="fg-late-tag">{t('hq.fg.late_sent')}</small>}
                </button>
              ))}
            </div>
          </section>

          {shown.columns.length === 0 ? (
            /* لا أرقام معتمدة: رسالة وحدة واضحة بدل جدول ورسم فاضيين */
            <section className="card fg-empty">
              <div className="fg-empty-ic" aria-hidden="true">▦</div>
              <h2>{t('hq.fg.empty_title')}</h2>
              <p className="ov-muted">{t('hq.fg.empty_hint')}</p>
              <button className="ca-btn" onClick={() => navigate('/monthly')}>{t('hq.fg.go_monthly')}</button>
            </section>
          ) : (
          <>
          {/* FR-66: تنبيه المجموع الجزئي */}
          {shown.partial && (
            <div className="cp-returned fg-partial">
              <b>{t('hq.fg.partial')}</b> — {t('hq.fg.missing')}: {shown.missing.join('، ')}
            </div>
          )}

          {/* أهم المؤشرات مع التغيّر عن الشهر السابق */}
          {shown.kpis && (
            <div className="fg-kpis">
              {shown.kpis.map((k) => (
                <div key={k.key} className="card fg-kpi">
                  <span className="fg-kpi-lbl">{t(`hq.fg.kpi.${k.key}`)}</span>
                  <b className="fg-kpi-val lat">{num(k.value)}</b>
                  {k.prev === null ? (
                    <small className="fg-chg">{t('hq.fg.no_prev_short')}</small>
                  ) : (
                    <small className={`fg-chg ${k.change > 0 ? 'up' : k.change < 0 ? 'down' : ''}`}>
                      {k.change === null ? '—' : <bdi dir="ltr">{k.change > 0 ? '▲' : k.change < 0 ? '▼' : '•'} {Math.abs(k.change)}%</bdi>}
                      <span className="ov-muted"> {t('hq.fg.vs_prev')}</span>
                    </small>
                  )}
                </div>
              ))}
            </div>
          )}

          {/* الجدول بترتيب ملف الشركة */}
          <section className="card ib-card">
            {(
              <div className="ov-table-wrap" >
                <table className="ov-table fg-table">
                  <thead><tr>
                    <th className="fg-item">{t('rep.item')}</th>
                    {shown.columns.map((c) => <th key={c.key} className="fg-n">{shown.mode === 'site' ? ym(c.label) : c.label}</th>)}
                <th className="fg-n fg-total">{t('rep.total')}</th>
                  </tr></thead>
                  <tbody>
                    {shown.sections.map((sec) => (
                      <SectionRows key={sec.key} sec={sec} columns={shown.columns} chartKey={chartKey} onPick={setChartKey} />
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </section>

          <p className="ov-muted fg-hint">{t('hq.fg.chart_hint')}</p>
          <Chart itemKey={chartKey} month={shown.month} sections={shown.sections} />
          </>
          )}
        </div>
      )}
    </div>
  )
}

function SectionRows({ sec, columns, chartKey, onPick }) {
  return (
    <>
      <tr className="fg-grp"><td colSpan={columns.length + 2}>{sec.title}</td></tr>
      {sec.rows.map((r) => (
        <tr key={r.key} className={`ib-click ${chartKey === r.key ? 'fg-on' : ''}`} onClick={() => onPick(r.key)}>
          <td className="fg-item">{r.label} <span className={`mo-src mo-${r.source}`}>{r.source}</span></td>
          {columns.map((c) => <td key={c.key} className="fg-n lat">{num(r.values[c.key])}</td>)}
          <td className="fg-n fg-total lat">{num(r.total)}</td>
        </tr>
      ))}
    </>
  )
}

// ===== رسم بند عبر أشهر السنة: خط لكل حقل، والمجموع متقطع =====
function Chart({ itemKey, month, sections }) {
  const { t } = useTranslation()
  const [res, setRes] = useState({ key: null, data: null })
  const [hover, setHover] = useState(null)
  const key = `${itemKey}|${month}`
  const d = res.key === key ? res.data : null

  useEffect(() => {
    api.get('/hq/figures/series', { params: { key: itemKey, month } })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key, itemKey, month])

  const label = sections.flatMap((s) => s.rows.map((r) => ({ ...r, sec: s.title }))).find((r) => r.key === itemKey)
  if (!d) return <section className="card"><div className="ov-muted">{d === false ? t('hq.load_error') : t('hq.loading')}</div></section>

  const W = 760, H = 240, P = { l: 52, r: 16, t: 14, b: 28 }
  const n = d.months.length
  const all = [...d.total, ...d.sites.flatMap((s) => s.values)].filter((v) => v !== null)
  const max = Math.max(1, ...all)
  const x = (i) => P.l + (n === 1 ? (W - P.l - P.r) / 2 : (i * (W - P.l - P.r)) / (n - 1))
  const y = (v) => P.t + (1 - v / max) * (H - P.t - P.b)
  const line = (vals) => vals.map((v, i) => (v === null ? null : `${x(i)},${y(v)}`)).filter(Boolean).join(' ')

  return (
    <section className="card fg-chart">
      <h2 className="card-h" >{label ? `${label.sec} — ${label.label}` : ''}</h2>
      {all.length === 0 ? <div className="ov-empty">{t('hq.fg.empty')}</div> : (
        <>
          <div className="fg-legend">
            <span><i className="fg-sw fg-sw-total" />{t('hq.fg.total')}</span>
            {d.sites.map((s, i) => <span key={s.code}><i className="fg-sw" style={{ background: COLORS[i % COLORS.length] }} />{s.name}</span>)}
          </div>
          <div className="fg-svg-wrap" dir="ltr" onMouseLeave={() => setHover(null)}>
            <svg viewBox={`0 0 ${W} ${H}`} className="fg-svg" role="img" aria-label={label?.label || itemKey}>
              {[0, 0.5, 1].map((f) => (
                <g key={f}>
                  <line x1={P.l} x2={W - P.r} y1={P.t + f * (H - P.t - P.b)} y2={P.t + f * (H - P.t - P.b)} className="fg-grid" />
                  <text x={P.l - 8} y={P.t + f * (H - P.t - P.b) + 4} className="fg-ax" textAnchor="end">{num(max * (1 - f))}</text>
                </g>
              ))}
              {d.months.map((m, i) => <text key={m} x={x(i)} y={H - 8} className="fg-ax" textAnchor="middle">{m.slice(5)}</text>)}
              {hover !== null && <line x1={x(hover)} x2={x(hover)} y1={P.t} y2={H - P.b} className="fg-cross" />}
              <polyline points={line(d.total)} className="fg-line fg-line-total" />
              {d.sites.map((s, i) => (
                <g key={s.code} style={{ color: COLORS[i % COLORS.length] }}>
                  <polyline points={line(s.values)} className="fg-line" />
                  {s.values.map((v, j) => v !== null && <circle key={j} cx={x(j)} cy={y(v)} r="3.5" className="fg-dot" />)}
                </g>
              ))}
              {d.months.map((m, i) => (
                <rect key={m} x={x(i) - (W - P.l - P.r) / Math.max(n - 1, 1) / 2} y={P.t} height={H - P.t - P.b}
                  width={(W - P.l - P.r) / Math.max(n - 1, 1)} fill="transparent" onMouseEnter={() => setHover(i)} />
              ))}
            </svg>
            {hover !== null && (
              <div className={`fg-tip ${hover > n * 0.7 ? 'at-end' : hover < n * 0.3 ? 'at-start' : ''}`} style={{ left: `${(x(hover) / W) * 100}%` }}>
                <b>{ym(d.months[hover])}</b>
                <span>{t('hq.fg.total')}: {num(d.total[hover])}</span>
                {d.sites.map((s, i) => (
                  <span key={s.code}><i className="fg-sw" style={{ background: COLORS[i % COLORS.length] }} />{s.name}: {num(s.values[hover])}</span>
                ))}
              </div>
            )}
          </div>
        </>
      )}
    </section>
  )
}
