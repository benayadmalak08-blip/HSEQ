import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import { RiskBadge } from './Overview'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'
import './Archive.css'

// UC-25 / FR-100، FR-101: أرشيف الإدارة للقراءة فقط — كل الحقول
// قسمين: البلاغات والتقارير، والبحث بالرقم أو العنوان أو المكان، والتصفية بالسنة والحقل
// فتح العنصر: صفحته العادية (مغلق، فما فيهاش أي إجراء)، والتقرير السابق PDF يتفتح كما هو

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
// رابط ملف التخزين على الباك إند (نفس عنوان الـ API بدون /api)
const fileUrl = (u) => (u && u.startsWith('/') ? String(api.defaults.baseURL).replace(/\/api\/?$/, '') + u : u)

export default function Archive() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [tab, setTab] = useState('cases')
  const [site, setSite] = useState('')
  const [year, setYear] = useState('')
  const [q, setQ] = useState('')
  const [query, setQuery] = useState('')
  const [page, setPage] = useState(1)
  const [res, setRes] = useState({ key: null, data: null })

  useEffect(() => {
    const id = setTimeout(() => setQuery(q.trim()), 350)
    return () => clearTimeout(id)
  }, [q])

  const key = JSON.stringify({
    tab, ...(site && { site }), ...(year && { year }), ...(query && { q: query }), ...(tab === 'cases' && { page }),
  })
  const data = res.key === key ? res.data : null
  const shown = res.data && JSON.parse(res.key).tab === tab ? res.data : null
  const stale = shown && data === null

  useEffect(() => {
    const { tab: which, ...params } = JSON.parse(key)
    api.get(`/hq/archive/${which}`, { params })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key])

  const change = (setter) => (e) => { setter(e.target.value); setPage(1) }
  const switchTab = (x) => { setTab(x); setYear(''); setPage(1) }

  const rows = tab === 'cases' ? shown?.data : shown?.items
  const count = tab === 'cases' ? shown?.total : shown?.items?.length
  const pages = tab === 'cases' && shown ? Math.max(1, shown.last_page || 1) : 1
  const filtered = site || year || query

  const openReport = (r) => {
    if (r.kind === 'legacy') window.open(fileUrl(r.url), '_blank', 'noopener')
    else navigate(r.kind === 'weekly' ? `/weekly-reports/${r.id}` : `/monthly-reports/${r.id}`)
  }

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.ar.title')}</h1>
        
        </div>
      </div>

      <div className="cp-tabs" role="tablist">
        {['cases', 'reports'].map((x) => (
          <button key={x} role="tab" aria-selected={tab === x} className={tab === x ? 'on' : ''} onClick={() => switchTab(x)}>
            {t(`hq.ar.tab_${x}`)}
          </button>
        ))}
      </div>

      <div className="ib-bar ar-bar">
        <select className="ib-select" value={site} onChange={change(setSite)} aria-label={t('hq.col.site')}>
          <option value="">{t('hq.all_sites')}</option>
          {(shown?.sites || []).map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
        </select>
        <select className="ib-select" value={year} onChange={change(setYear)} aria-label={t('hq.ar.year')}>
          <option value="">{t('hq.ar.all_years')}</option>
          {(shown?.years || []).map((y) => <option key={y} value={y}>{y}</option>)}
        </select>
        <input className="ib-search" type="search" value={q} onChange={change(setQ)}
          placeholder={t(tab === 'cases' ? 'hq.ar.search_cases' : 'hq.ar.search_reports')} aria-label={t('hq.ar.search_cases')} />
        {shown && <span className="ov-muted ar-count">{t('hq.ar.count', { n: count })}</span>}
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}

      <section className="card ib-card">
        {!shown && data === null && <div className="ov-muted ov-pad">{t('hq.loading')}</div>}
        {shown && rows.length === 0 && (
          <div className="ov-empty ib-empty">{filtered ? t('hq.no_results') : t(`hq.ar.empty_${tab}`)}</div>
        )}

        {shown && rows.length > 0 && tab === 'cases' && (
          <div className={`ov-table-wrap ${stale ? 'ib-loading' : ''}`}>
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.col.ref')}</th><th>{t('hq.col.date')}</th><th>{t('hq.col.site')}</th><th>{t('hq.col.type')}</th>
                <th>{t('hq.col.title')}</th><th>{t('hq.ar.place')}</th><th>{t('hq.col.risk')}</th>
              </tr></thead>
              <tbody>
                {rows.map((c) => (
                  <tr key={c.id} className="ib-click" onClick={() => navigate(`/cases/${c.id}`)}>
                    <td className="lat">
                      {c.reference_no || '—'}
                      {c.is_imported && <span className="ov-wk rg-imp">{t('hq.imported')}</span>}
                    </td>
                    <td className="lat">{fmt(c.event_date)}</td>
                    <td>{c.site}</td>
                    <td><span className="ib-kind"><b className="lat">{c.case_type_code}</b>{t(`hq.type.${c.case_type_code}`)}</span></td>
                    <td className="ib-title">{c.title || '—'}</td>
                    <td>{c.location || '—'}</td>
                    <td>{c.risk_level ? <RiskBadge level={c.risk_level} score={c.risk_score} /> : <span className="ov-muted">—</span>}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {shown && rows.length > 0 && tab === 'reports' && (
          <div className={`ov-table-wrap ${stale ? 'ib-loading' : ''}`}>
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.ar.report')}</th><th>{t('hq.col.site')}</th><th>{t('hq.ar.kind')}</th><th>{t('hq.ar.period')}</th><th />
              </tr></thead>
              <tbody>
                {rows.map((r) => (
                  <tr key={`${r.kind}-${r.id}`} className="ib-click" onClick={() => openReport(r)}>
                    <td className="lat">{r.title || '—'}</td>
                    <td>{r.site}</td>
                    <td><span className={`ar-kind ar-${r.kind}`}>{t(`hq.ar.kind_${r.kind}`)}</span></td>
                    <td className="lat">{r.kind === 'legacy' ? t(`hq.ar.legacy_${r.period}`) : r.period}</td>
                    <td className="ar-open">{r.kind === 'legacy' ? t('hq.ar.open_pdf') : t('hq.ar.open')}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {shown && pages > 1 && (
          <div className="rg-pager">
            <button className="ca-btn" disabled={page <= 1} onClick={() => setPage(page - 1)}>{t('hq.registry.prev')}</button>
            <span className="ov-muted">{t('hq.registry.page', { p: page, n: pages })}</span>
            <button className="ca-btn" disabled={page >= pages} onClick={() => setPage(page + 1)}>{t('hq.registry.next')}</button>
          </div>
        )}
      </section>
    </div>
  )
}