import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import { RiskBadge } from './Overview'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'

// UC-41 / FR-31: الوارد — ما وصل إلى مرحلة المستخدم من بلاغات وتقارير
// مع البحث (الرقم أو العنوان) والتصفية (النوع والحقل)

const TYPES = ['all', 'case', 'weekly_report', 'monthly_report']

// «منذ 3 ساعات» حسب لغة الواجهة
function since(at, lng) {
  if (!at) return '—'
  const diff = (new Date(at.replace(' ', 'T')) - Date.now()) / 1000
  const rtf = new Intl.RelativeTimeFormat(lng?.startsWith('en') ? 'en' : 'ar', { numeric: 'auto' })
  const abs = Math.abs(diff)
  if (abs < 3600) return rtf.format(Math.round(diff / 60), 'minute')
  if (abs < 86400) return rtf.format(Math.round(diff / 3600), 'hour')
  return rtf.format(Math.round(diff / 86400), 'day')
}

const fmt = (d) => (d ? d.split('-').reverse().join('/') : '—')

// العنوان: البلاغ بعنوانه، والأسبوعي بفترته، والشهري بشهره
const title = (it) => {
  if (it.type === 'weekly_report') return `${fmt(it.period_from)} – ${fmt(it.period_to)}`
  if (it.type === 'monthly_report') return fmt(it.month)
  return it.title || '—'
}

// صفحة كل نوع
const LINK = {
  case: (id) => `/cases/${id}`,
  weekly_report: (id) => `/weekly-reports/${id}`,
  monthly_report: (id) => `/monthly-reports/${id}`,
}

export default function Inbox() {
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [type, setType] = useState('all')
  const [site, setSite] = useState('')
  const [q, setQ] = useState('')
  const [query, setQuery] = useState('')            // البحث بعد التوقف عن الكتابة
  const [res, setRes] = useState({ key: null, data: null })

  // تأخير البحث شوية باش ما نطلبوش مع كل حرف
  useEffect(() => {
    const id = setTimeout(() => setQuery(q.trim()), 350)
    return () => clearTimeout(id)
  }, [q])

  const key = `${type}|${site}|${query}`
  const data = res.key === key ? res.data : null   // null = يحمّل، false = خطأ

  useEffect(() => {
    const params = { ...(type !== 'all' && { type }), ...(site && { site }), ...(query && { q: query }) }
    api.get('/hq/inbox', { params })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key, type, site, query])

  // آخر رد وصل يقعد ظاهر (باهت) وقت تحميل التصفية الجديدة
  const shown = res.data || null
  const stale = shown && data === null
  const filtered = type !== 'all' || site || query

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.inbox')}</h1>
          <p className="dash-sub">
            {shown ? `${t('hq.inbox_sub')} «${t(`hq.stage.${shown.stage}`)}»` : t('hq.loading')}
          </p>
        </div>
      </div>

      {/* التصفية: النوع (بأعداده)، والحقل، والبحث */}
      <div className="ib-bar">
        <div className="ov-seg" role="tablist">
          {TYPES.map((k) => (
            <button key={k} role="tab" aria-selected={type === k} className={type === k ? 'on' : ''} onClick={() => setType(k)}>
              {t(`hq.kind.${k}`)} <span className="ib-n lat">{shown ? shown.counts[k] : ''}</span>
            </button>
          ))}
        </div>
        <select className="ib-select" value={site} onChange={(e) => setSite(e.target.value)} aria-label={t('hq.col.site')}>
          <option value="">{t('hq.all_sites')}</option>
          {(shown?.sites || []).map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
        </select>
        <input className="ib-search" type="search" value={q} onChange={(e) => setQ(e.target.value)}
          placeholder={t('hq.search_hint')} aria-label={t('hq.search_hint')} />
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}

      <section className="card ib-card">
        {!shown && data === null && <div className="ov-muted ov-pad">{t('hq.loading')}</div>}

        {/* 2ب: لا يوجد وارد */}
        {data && data.items.length === 0 && (
          <div className="ov-empty ib-empty">{filtered ? t('hq.no_results') : t('hq.inbox_empty')}</div>
        )}

        {shown && shown.items.length > 0 && (
          <div className={`ov-table-wrap ${stale ? 'ib-loading' : ''}`}>
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.col.kind')}</th><th>{t('hq.col.ref')}</th><th>{t('hq.col.site')}</th>
                <th>{t('hq.col.title')}</th><th>{t('hq.col.risk')}</th><th>{t('hq.col.arrived')}</th><th>{t('hq.col.status')}</th>
              </tr></thead>
              <tbody>
                {shown.items.map((it) => (
                  <tr key={`${it.type}-${it.id}`}
                    className={LINK[it.type] ? 'ib-click' : ''}
                    onClick={LINK[it.type] ? () => navigate(LINK[it.type](it.id)) : undefined}>
                    <td>
                      <span className={`ib-kind ib-kind-${it.type}`}>
                        {it.type === 'case' ? <b className="lat">{it.case_type}</b> : null}
                        {t(`hq.kind.${it.type}`)}
                      </span>
                    </td>
                    <td className="lat">{it.reference_no || '—'}</td>
                    <td>{it.site}</td>
                    <td className="ib-title">{title(it)}</td>
                    <td>{it.type === 'case' ? <RiskBadge level={it.risk_level} score={it.risk_score} /> : <span className="ov-muted">—</span>}</td>
                    <td title={it.arrived_at || ''}>{since(it.arrived_at, i18n.language)}</td>
                    <td>
                      {it.return_reason && <span className="ov-wk ov-wk-returned" title={it.return_reason}>{t('hq.returned')}</span>}
                      {it.type === 'case' && it.claimed_by_me && <span className="ov-wk ib-mine">{t('hq.claimed_by_me')}</span>}
                      {it.type === 'case' && !it.claimed && <span className="ov-wk">{t('hq.not_claimed')}</span>}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  )
}
