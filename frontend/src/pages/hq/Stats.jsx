import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import { PERIODS, periodRange } from './period'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './Figures.css'
import './Stats.css'

// FR-92: إحصائيات الفترة — البلاغات حسب الحقل والمجال والنوع والخطورة،
// والقواعد الذهبية والأسباب المباشرة الأكثر، والإجراءات لكل مجال، ونسبة المغلق في موعده،
// وعدد حالات عدم المطابقة، والأيام منذ آخر LTI

const RISK_COLORS = { High: '#d9353d', Medium: '#e8893a', Low: '#4fa06e', none: '#8a8e98' }
const DOMAIN_COLORS = { Safety: '#c9a24a', Health: '#4f8fd6', Environment: '#4fa06e', none: '#8a8e98' }
const TYPES = ['UA', 'UC', 'NM', 'INC']

export default function Stats() {
  const { t } = useTranslation()
  const [period, setPeriod] = useState('year')
  const [site, setSite] = useState('')
  const [res, setRes] = useState({ key: null, data: null })

  const key = JSON.stringify({ ...(site && { site }), ...periodRange(period) })
  const data = res.key === key ? res.data : null
  const shown = res.data || null

  useEffect(() => {
    api.get('/hq/stats', { params: JSON.parse(key) })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key])

  const s = shown
  const pick = (obj, keys, label, color) => keys
    .map((k) => ({ key: k, label: label(k), n: Number(obj?.[k] || 0), color: color?.(k) }))
    .filter((r) => r.n > 0 || keys.length <= 4)

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.st.title')}</h1>
          <p className="dash-sub">{t('hq.st.sub')}</p>
        </div>
      </div>

      <div className="card fg-bar">
        <label className="fg-field">
          <span className="fg-lbl">{t('hq.registry.period')}</span>
          <select className="ib-select" value={period} onChange={(e) => setPeriod(e.target.value)}>
            {PERIODS.filter((p) => p !== 'custom').map((p) => <option key={p} value={p}>{t(`hq.registry.per.${p}`)}</option>)}
          </select>
        </label>
        <label className="fg-field">
          <span className="fg-lbl">{t('hq.col.site')}</span>
          <select className="ib-select" value={site} onChange={(e) => setSite(e.target.value)}>
            <option value="">{t('hq.all_sites')}</option>
            {(s?.sites || []).map((x) => <option key={x.code} value={x.code}>{x.name}</option>)}
          </select>
        </label>
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}
      {!s && data !== false && <p className="dash-sub">{t('hq.loading')}</p>}

      {s && (
        <div className={data === null ? 'ib-loading' : ''}>
          {/* المؤشرات */}
          <div className="st-kpis">
            <Kpi label={t('hq.st.k_total')} value={s.total} />
            <Kpi label={t('hq.st.k_ontime')} value={s.on_time.pct === null ? '—' : `${s.on_time.pct}%`}
              note={t('hq.st.k_ontime_note', { a: s.on_time.on_time, b: s.on_time.closed })} />
            <Kpi label={t('hq.st.k_nc')} value={s.nc_count} />
            <Kpi label={t('hq.st.k_lti')} value={s.lti.days === null ? '—' : s.lti.days}
              note={s.lti.last ? t('hq.st.k_lti_note', { d: s.lti.last.split('-').reverse().join('/') }) : t('hq.st.k_lti_none')}
              tone={s.lti.days === null ? '' : 'good'} />
          </div>

          <div className="st-grid">
            <Bars title={t('hq.st.by_site')} rows={s.by_site.map((r) => ({ ...r }))} empty={t('hq.st.none')} />
            <Bars title={t('hq.st.by_risk')} empty={t('hq.st.none')}
              rows={pick(s.by_risk, ['High', 'Medium', 'Low', 'none'], (k) => (k === 'none' ? t('hq.st.unrated') : t(`hq.risk.${k}`)), (k) => RISK_COLORS[k])
                .filter((r) => r.key !== 'none' || r.n > 0)} />
            <Bars title={t('hq.st.by_domain')} empty={t('hq.st.none')}
              rows={pick(s.by_domain, ['Safety', 'Health', 'Environment', 'none'], (k) => (k === 'none' ? t('hq.st.no_domain') : t(`hq.domain.${k}`)), (k) => DOMAIN_COLORS[k])
                .filter((r) => r.key !== 'none' || r.n > 0)} />
            <Bars title={t('hq.st.by_type')} empty={t('hq.st.none')}
              rows={pick(s.by_type, TYPES, (k) => t(`hq.type.${k}`))} />
            <Bars title={t('hq.st.rules')} rows={s.rules} empty={t('hq.st.none')} />
            <Bars title={t('hq.st.causes')} rows={s.causes} empty={t('hq.st.none_causes')} />
            <ActionsCard rows={s.actions} t={t} />
          </div>
        </div>
      )}
    </div>
  )
}

function Kpi({ label, value, note, tone = '' }) {
  return (
    <div className={`card fg-kpi st-kpi ${tone}`}>
      <span className="fg-kpi-lbl">{label}</span>
      <span className="fg-kpi-val">{value}</span>
      {note && <span className="st-note">{note}</span>}
    </div>
  )
}

// أعمدة أفقية: الاسم، والشريط، والعدد
function Bars({ title, rows, empty }) {
  const max = Math.max(1, ...rows.map((r) => Number(r.n)))
  const total = rows.every((r) => Number(r.n) === 0)
  return (
    <section className="card st-card">
      <h2 className="fg-h">{title}</h2>
      {rows.length === 0 || total ? <p className="st-empty">{empty}</p> : (
        <ul className="st-bars">
          {rows.map((r) => (
            <li key={r.key ?? r.label} title={`${r.label}: ${r.n}`}>
              <span className="st-lbl">{r.label}</span>
              <span className="st-track">
                {Number(r.n) > 0 && <i style={{ width: `${(Number(r.n) / max) * 100}%`, background: r.color || 'var(--bronze)' }} />}
              </span>
              <b className="st-n">{r.n}</b>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

// الإجراءات لكل مجال: شريط مقسوم مغلق / معلّق، ومعاه المتأخر
function ActionsCard({ rows, t }) {
  const any = rows.some((r) => r.issued > 0)
  const max = Math.max(1, ...rows.map((r) => r.issued))
  return (
    <section className="card st-card st-wide">
      <h2 className="fg-h">{t('hq.st.actions')}</h2>
      <div className="fg-legend">
        <span><i className="st-sw" style={{ background: '#4fa06e' }} />{t('hq.st.closed')}</span>
        <span><i className="st-sw" style={{ background: '#e8893a' }} />{t('hq.st.pending')}</span>
      </div>
      {!any ? <p className="st-empty">{t('hq.st.none_actions')}</p> : (
        <ul className="st-bars">
          {rows.map((r) => (
            <li key={r.key} title={`${t('hq.st.issued')}: ${r.issued} · ${t('hq.st.closed')}: ${r.closed} · ${t('hq.st.pending')}: ${r.pending}`}>
              <span className="st-lbl">{r.key === 'none' ? t('hq.st.no_domain') : t(`hq.domain.${r.key}`)}</span>
              <span className="st-track st-split" style={{ '--w': `${(r.issued / max) * 100}%` }}>
                {r.closed > 0 && <i style={{ flex: r.closed, background: '#4fa06e' }} />}
                {r.pending > 0 && <i style={{ flex: r.pending, background: '#e8893a' }} />}
              </span>
              <span className="st-act-n">
                <b>{r.issued}</b>
                <small>{t('hq.st.act_line', { c: r.closed, p: r.pending })}</small>
                {r.late > 0 && <small className="st-late">{t('hq.st.late_n', { n: r.late })}</small>}
              </span>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}