import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import { RiskBadge, StageBadge } from './Overview'
import ExportModal from './ExportModal'
import { PERIODS, periodRange } from './period'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'

// UC-21 / FR-88، FR-89: سجل البلاغات — بلاغات كل الحقول بعد وصولها إلى الإدارة
// البحث بالرقم أو العنوان أو الوصف، والتصفية بالحقل والمجال والحالة والفترة (تاريخ الحدث)
// UC-52 / FR-90: التصدير إلى Excel من نافذة تبدأ بنفس التصفية

const DOMAINS = ['Safety', 'Health', 'Environment']
const STATUSES = ['open', 'closed']

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

export default function Registry() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [site, setSite] = useState('')
  const [domain, setDomain] = useState('')
  const [status, setStatus] = useState('')
  const [period, setPeriod] = useState('all')
  const [from, setFrom] = useState('')
  const [to, setTo] = useState('')
  const [q, setQ] = useState('')
  const [query, setQuery] = useState('')            // البحث بعد التوقف عن الكتابة
  const [page, setPage] = useState(1)
  const [res, setRes] = useState({ key: null, data: null })
  const [exporting, setExporting] = useState(false) // النافذة مفتوحة

  // تأخير البحث شوية باش ما نطلبوش مع كل حرف
  useEffect(() => {
    const id = setTimeout(() => setQuery(q.trim()), 350)
    return () => clearTimeout(id)
  }, [q])

  const params = {
    ...(site && { site }), ...(domain && { domain }), ...(status && { status }), ...(query && { q: query }),
    ...periodRange(period, from, to), page,
  }
  const key = JSON.stringify(params)
  const data = res.key === key ? res.data : null   // null = يحمّل، false = خطأ

  useEffect(() => {
    api.get('/hq/registry', { params: JSON.parse(key) })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key])

  // أي تغيير في التصفية يرجّع للصفحة الأولى
  const change = (setter) => (e) => { setter(e.target.value); setPage(1) }

  const shown = res.data || null
  const stale = shown && data === null
  const pages = shown ? Math.max(1, Math.ceil(shown.total / shown.per_page)) : 1
  const filtered = site || domain || status || query || period !== 'all'

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.registry.title')}</h1>
          <p className="dash-sub">{shown ? t('hq.registry.sub', { n: shown.total }) : t('hq.loading')}</p>
        </div>
        <button className="ca-btn ca-main" disabled={!shown} onClick={() => setExporting(true)}>
          {t('hq.registry.export')}
        </button>
      </div>

      {/* التصفية: الحقل، والمجال، والحالة، والفترة، والبحث */}
      <div className="ib-bar">
        <select className="ib-select" value={site} onChange={change(setSite)} aria-label={t('hq.col.site')}>
          <option value="">{t('hq.all_sites')}</option>
          {(shown?.sites || []).map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
        </select>
        <select className="ib-select" value={domain} onChange={change(setDomain)} aria-label={t('hq.f.domain')}>
          <option value="">{t('hq.registry.all_domains')}</option>
          {DOMAINS.map((d) => <option key={d} value={d}>{t(`hq.domain.${d}`)}</option>)}
        </select>
        <select className="ib-select" value={status} onChange={change(setStatus)} aria-label={t('hq.col.status')}>
          <option value="">{t('hq.registry.all_status')}</option>
          {STATUSES.map((s) => <option key={s} value={s}>{t(`hq.registry.status.${s}`)}</option>)}
        </select>
        <select className="ib-select" value={period} onChange={change(setPeriod)} aria-label={t('hq.registry.period')}>
          {PERIODS.map((p) => <option key={p} value={p}>{t(`hq.registry.per.${p}`)}</option>)}
        </select>
        {period === 'custom' && (
          <>
            <input type="date" className="ib-select" value={from} max={to || undefined} onChange={change(setFrom)} aria-label={t('hq.registry.from')} />
            <input type="date" className="ib-select" value={to} min={from || undefined} onChange={change(setTo)} aria-label={t('hq.registry.to')} />
          </>
        )}
        <input className="ib-search" type="search" value={q} onChange={change(setQ)}
          placeholder={t('hq.registry.search_hint')} aria-label={t('hq.registry.search_hint')} />
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}

      <section className="card ib-card">
        {!shown && data === null && <div className="ov-muted ov-pad">{t('hq.loading')}</div>}

        {/* 2أ: لا نتائج */}
        {data && data.items.length === 0 && (
          <div className="ov-empty ib-empty">{filtered ? t('hq.no_results') : t('hq.registry.empty')}</div>
        )}

        {shown && shown.items.length > 0 && (
          <div className={`ov-table-wrap ${stale ? 'ib-loading' : ''}`}>
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.col.ref')}</th><th>{t('hq.col.date')}</th><th>{t('hq.col.site')}</th><th>{t('hq.col.type')}</th>
                <th>{t('hq.f.domain')}</th><th>{t('hq.col.title')}</th><th>{t('hq.col.risk')}</th><th>{t('hq.col.stage')}</th>
              </tr></thead>
              <tbody>
                {shown.items.map((c) => (
                  <tr key={c.id} className="ib-click" onClick={() => navigate(`/cases/${c.id}`)}>
                    <td className="lat">
                      {c.reference_no || '—'}
                      {c.is_imported && <span className="ov-wk rg-imp">{t('hq.imported')}</span>}
                    </td>
                    <td className="lat">{fmt(c.event_date)}</td>
                    <td>{c.site}</td>
                    <td><span className="ib-kind"><b className="lat">{c.type}</b>{t(`hq.type.${c.type}`)}</span></td>
                    <td>{c.domain ? t(`hq.domain.${c.domain}`) : '—'}</td>
                    <td className="ib-title">{c.title || '—'}</td>
                    <td>{c.risk_level ? <RiskBadge level={c.risk_level} score={c.risk_score} /> : <span className="ov-muted">—</span>}</td>
                    <td><StageBadge stage={c.stage} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {/* الصفحات */}
        {shown && pages > 1 && (
          <div className="rg-pager">
            <button className="ca-btn" disabled={page <= 1} onClick={() => setPage(page - 1)}>{t('hq.registry.prev')}</button>
            <span className="ov-muted">{t('hq.registry.page', { p: page, n: pages })}</span>
            <button className="ca-btn" disabled={page >= pages} onClick={() => setPage(page + 1)}>{t('hq.registry.next')}</button>
          </div>
        )}
      </section>

      {/* نافذة التصدير: تبدأ بنفس تصفية الصفحة */}
      {exporting && (
        <ExportModal
          initial={{ period, from, to, status: status || 'all', site, domain, q: query }}
          sites={shown?.sites || []}
          onClose={() => setExporting(false)}
        />
      )}
    </div>
  )
}
