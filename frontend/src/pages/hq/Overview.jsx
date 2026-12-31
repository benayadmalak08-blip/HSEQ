import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../context/AuthContext'
import api from '../../services/api'
import '../Dashboard.css'
import './Overview.css'

// UC-54 / FR-93: النظرة العامة لأدوار الإدارة الأربعة
// المؤشرات الستة قابلة للضغط، وتفتح قائمة العناصر التي يمثلها الرقم (المسار 2أ)

const PERIODS = ['week', 'month', 'year']

// لكل مؤشر: هل هو «تنبيه» (أحمر لو أكبر من صفر)؟ وهل يتبع الفترة؟
const KPIS = [
  { key: 'cases', alert: false, byPeriod: true },
  { key: 'open', alert: false, byPeriod: false },
  { key: 'incidents', alert: false, byPeriod: true },
  { key: 'late_actions', alert: true, byPeriod: false },
  { key: 'weekly_missing', alert: true, byPeriod: false },
  { key: 'high_open', alert: true, byPeriod: false },
]

const fmt = (d) => (d ? d.split('-').reverse().join('/') : '—')

export function RiskBadge({ level, score }) {
  const { t } = useTranslation()
  if (!level) return <span className="ov-muted">—</span>
  return (
    <span className={`ov-risk ov-risk-${level}`}>
      <span className="lat">{score}</span> · {t(`hq.risk.${level}`)}
    </span>
  )
}

export function StageBadge({ stage }) {
  const { t } = useTranslation()
  return <span className={`ov-stage ov-stage-${stage}`}>{t(`hq.stage.${stage}`)}</span>
}

export default function Overview() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [period, setPeriod] = useState(() => {
    try {
      const p = localStorage.getItem('hq_ov_period')
      return PERIODS.includes(p) ? p : 'month'
    } catch { return 'month' }
  })
  // الرد مربوط بفترته: لو تبدلت الفترة يرجع «يحمّل» بدون setState داخل الـ effect
  const [res, setRes] = useState({ period: null, data: null })
  const data = res.period === period ? res.data : null   // null = يحمّل، false = خطأ
  const [high, setHigh] = useState(null)
  const [open, setOpen] = useState(null)      // المؤشر المفتوح في النافذة

  useEffect(() => {
    api.get('/hq/overview', { params: { period } })
      .then((r) => setRes({ period, data: r.data }))
      .catch(() => setRes({ period, data: false }))
  }, [period])

  const choose = (p) => {
    setPeriod(p)
    try { localStorage.setItem('hq_ov_period', p) } catch { /* المتصفح يمنع التخزين */ }
  }

  // البلاغات عالية الخطورة المفتوحة (لا تتبع الفترة)
  useEffect(() => {
    api.get('/hq/overview/items', { params: { kpi: 'high_open' } })
      .then((r) => setHigh(r.data.items))
      .catch(() => setHigh(false))
  }, [])

  const k = data?.kpis
  const periodText = data ? `${fmt(data.from)} – ${fmt(data.to)}` : ''
  const sub = (kpi) => {
    if (!data) return ''
    if (kpi.key === 'weekly_missing') return `${t('hq.week_of')} ${fmt(data.week.from)} – ${fmt(data.week.to)}`
    return kpi.byPeriod ? periodText : t('hq.now')
  }
  const maxSite = Math.max(1, ...(data?.by_site || []).map((s) => s.count))

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.overview')}</h1>
          <p className="dash-sub">{t('dash.hello')}، {user?.name} — {t('hq.overview_sub')}</p>
        </div>
        <div className="ov-seg" role="tablist" aria-label={t('hq.period')}>
          {PERIODS.map((p) => (
            <button key={p} role="tab" aria-selected={period === p}
              className={period === p ? 'on' : ''} onClick={() => choose(p)}>
              {t(`hq.period_${p}`)}
            </button>
          ))}
        </div>
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}

      {/* المؤشرات الستة */}
      <div className="ov-tiles">
        {KPIS.map((kpi) => {
          const value = k ? k[kpi.key] : null
          const hot = kpi.alert && value > 0
          return (
            <button key={kpi.key} className={`tile ov-tile ${hot ? 'hot' : ''}`}
              onClick={() => value !== null && setOpen(kpi.key)} disabled={value === null}>
              <div className="tile-txt">
                <div className="tile-val">{value ?? '—'}</div>
                <div className="tile-lbl">{t(`hq.kpi.${kpi.key}`)}</div>
                <div className="tile-sub">{sub(kpi)}</div>
              </div>
            </button>
          )
        })}
      </div>

      <div className="dash-grid even">
        {/* توزيع بلاغات الفترة حسب الحقل */}
        <section className="card">
          <h2 className="card-h">{t('hq.by_site')} <small className="ov-h-sub">{periodText}</small></h2>
          {!data ? <div className="ov-muted">{data === false ? '—' : t('hq.loading')}</div> : (
            <ul className="ov-bars">
              {data.by_site.map((s) => (
                <li key={s.code} title={`${s.name}: ${s.count}`}>
                  <span className="ov-bar-name">{s.name}</span>
                  <span className="ov-bar-track">
                    <span className="ov-bar" style={{ width: `${(s.count / maxSite) * 100}%` }} />
                  </span>
                  <b className="ov-bar-val lat">{s.count}</b>
                </li>
              ))}
            </ul>
          )}
        </section>

        {/* البلاغات عالية الخطورة المفتوحة */}
        <section className="card">
          <h2 className="card-h">{t('hq.kpi.high_open')}</h2>
          {high === null && <div className="ov-muted">{t('hq.loading')}</div>}
          {high === false && <div className="ov-muted">—</div>}
          {Array.isArray(high) && high.length === 0 && <div className="ov-empty">{t('hq.none_high')}</div>}
          {Array.isArray(high) && high.length > 0 && (
            <ul className="ov-list">
              {high.slice(0, 6).map((c) => (
                <li key={c.id} className="ib-click" onClick={() => navigate(`/cases/${c.id}`)}>
                  <div className="ov-list-main">
                    <b className="lat">{c.reference_no}</b>
                    <span>{c.title || t(`hq.type.${c.type}`)}</span>
                  </div>
                  <div className="ov-list-meta">
                    <span>{c.site}</span>
                    <RiskBadge level={c.risk_level} score={c.risk_score} />
                  </div>
                </li>
              ))}
              {high.length > 6 && (
                <li className="ov-more"><button onClick={() => setOpen('high_open')}>{t('hq.view_all')} ({high.length})</button></li>
              )}
            </ul>
          )}
        </section>
      </div>

      {open && <ItemsModal kpi={open} period={period} onClose={() => setOpen(null)} />}
    </div>
  )
}

// ===== نافذة العناصر التي يمثلها الرقم =====
function ItemsModal({ kpi, period, onClose }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [res, setRes] = useState(null)

  useEffect(() => {
    api.get('/hq/overview/items', { params: { kpi, period } })
      .then((r) => setRes(r.data))
      .catch(() => setRes(false))
  }, [kpi, period])

  useEffect(() => {
    const esc = (e) => e.key === 'Escape' && onClose()
    document.addEventListener('keydown', esc)
    return () => document.removeEventListener('keydown', esc)
  }, [onClose])

  // خارج الصفحة (document.body)، لأن حركة دخول الصفحة تحبس position: fixed داخلها
  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3>{t(`hq.kpi.${kpi}`)} {Array.isArray(res?.items) && <span className="lat">({res.items.length})</span>}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>

        {res === null && <div className="ov-muted ov-pad">{t('hq.loading')}</div>}
        {res === false && <div className="ov-error ov-pad">{t('hq.load_error')}</div>}
        {res && res.items.length === 0 && <div className="ov-empty ov-pad">{t('hq.none')}</div>}

        {res?.kind === 'cases' && res.items.length > 0 && (
          <div className="ov-table-wrap">
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.col.ref')}</th><th>{t('hq.col.site')}</th><th>{t('hq.col.type')}</th>
                <th>{t('hq.col.title')}</th><th>{t('hq.col.date')}</th><th>{t('hq.col.risk')}</th><th>{t('hq.col.stage')}</th>
              </tr></thead>
              <tbody>
                {res.items.map((c) => (
                    <tr key={c.id} className="ib-click" onClick={() => navigate(`/cases/${c.id}`)}>
                    <td className="lat">{c.reference_no}</td>
                    <td>{c.site}</td>
                    <td className="lat">{c.type}</td>
                    <td>{c.title || '—'}</td>
                    <td className="lat">{fmt(c.event_date)}</td>
                    <td><RiskBadge level={c.risk_level} score={c.risk_score} /></td>
                    <td><StageBadge stage={c.stage} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {res?.kind === 'actions' && res.items.length > 0 && (
          <div className="ov-table-wrap">
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.col.ref')}</th><th>{t('hq.col.site')}</th><th>{t('hq.col.action')}</th>
                <th>{t('hq.col.department')}</th><th>{t('hq.col.due')}</th><th>{t('hq.col.days_late')}</th>
              </tr></thead>
              <tbody>
                {res.items.map((a) => (
                                   <tr key={a.id} className="ib-click" onClick={() => navigate(`/cases/${a.case_id}`)}>
                    <td className="lat">{a.reference_no}</td>
                    <td>{a.site}</td>
                    <td>{t(`hq.action_type.${a.type}`)} — {a.description}</td>
                    <td>{a.department}</td>
                    <td className="lat">{fmt(a.due_date)}</td>
                    <td><span className="ov-late lat">{a.days_late}</span></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {res?.kind === 'sites' && res.items.length > 0 && (
          <div className="ov-table-wrap">
            <p className="ov-muted ov-pad">{t('hq.week_of')} {fmt(res.week.from)} – {fmt(res.week.to)} · {t('hq.due')} {fmt(res.week.due)}</p>
            <table className="ov-table">
              <thead><tr><th>{t('hq.col.site')}</th><th>{t('hq.col.status')}</th></tr></thead>
              <tbody>
                {res.items.map((s) => (
                  <tr key={s.code}>
                    <td>{s.name}</td>
                    <td><span className={`ov-wk ov-wk-${s.status}`}>{t(`hq.weekly.${s.status}`)}</span></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>,
    document.body,
  )
}