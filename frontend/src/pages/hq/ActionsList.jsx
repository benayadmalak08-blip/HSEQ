import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'

// UC-16 / FR-46: متابعة إجراءات الحقول — للقراءة فقط
// فوق: المفتوحة والمتأخرة والمغلقة، وتحت: إجراءات كل الحقول، والمتأخر عليه «متأخر»
// الضغط على إجراء يفتح صفحة بلاغه (UC-40)

const STATUSES = ['open', 'late', 'closed']
const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

export default function ActionsList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [site, setSite] = useState('')
  const [status, setStatus] = useState('')
  const [q, setQ] = useState('')
  const [query, setQuery] = useState('')
  const [page, setPage] = useState(1)
  const [res, setRes] = useState({ key: null, data: null })

  useEffect(() => {
    const id = setTimeout(() => setQuery(q.trim()), 350)
    return () => clearTimeout(id)
  }, [q])

  const key = JSON.stringify({ ...(site && { site }), ...(status && { status }), ...(query && { q: query }), page })
  const data = res.key === key ? res.data : null

  useEffect(() => {
    api.get('/hq/actions', { params: JSON.parse(key) })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key])

  const shown = res.data || null
  const stale = shown && data === null
  const pages = shown ? Math.max(1, Math.ceil(shown.total / shown.per_page)) : 1

  // الرقم يصفّي حسب حالته، والضغط عليه مرة ثانية يرجّع الكل
  const pick = (s) => { setStatus(status === s ? '' : s); setPage(1) }

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.actions.title')}</h1>
          <p className="dash-sub">{t('hq.actions.sub')}</p>
        </div>
      </div>

      {/* الأرقام الثلاثة */}
      <div className="ov-tiles">
        {STATUSES.map((s) => (
          <button key={s} className={`tile ov-tile ${s === 'late' && shown?.totals.late > 0 ? 'hot' : ''} ${status === s ? 'al-on' : ''}`}
            aria-pressed={status === s} onClick={() => pick(s)}>
            <div className="tile-txt">
              <div className="tile-val">{shown ? shown.totals[s] : '—'}</div>
              <div className="tile-lbl">{t(`hq.actions.total.${s}`)}</div>
            </div>
          </button>
        ))}
      </div>

      {/* التصفية: الحقل، والحالة، والبحث */}
      <div className="ib-bar">
        <select className="ib-select" value={site} onChange={(e) => { setSite(e.target.value); setPage(1) }} aria-label={t('hq.col.site')}>
          <option value="">{t('hq.all_sites')}</option>
          {(shown?.sites || []).map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
        </select>
        <select className="ib-select" value={status} onChange={(e) => { setStatus(e.target.value); setPage(1) }} aria-label={t('hq.col.status')}>
          <option value="">{t('hq.registry.all_status')}</option>
          {STATUSES.map((s) => <option key={s} value={s}>{t(`hq.actions.total.${s}`)}</option>)}
        </select>
        <input className="ib-search" type="search" value={q} onChange={(e) => { setQ(e.target.value); setPage(1) }}
          placeholder={t('hq.actions.search_hint')} aria-label={t('hq.actions.search_hint')} />
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}

      <section className="card ib-card">
        {!shown && data === null && <div className="ov-muted ov-pad">{t('hq.loading')}</div>}

        {data && data.items.length === 0 && (
          <div className="ov-empty ib-empty">{site || status || query ? t('hq.no_results') : t('hq.actions.empty')}</div>
        )}

        {shown && shown.items.length > 0 && (
          <div className={`ov-table-wrap ${stale ? 'ib-loading' : ''}`}>
            <table className="ov-table">
              <thead><tr>
                <th>{t('hq.col.ref')}</th><th>{t('hq.col.site')}</th><th>{t('hq.col.kind')}</th><th>{t('hq.col.action')}</th>
                <th>{t('hq.col.department')}</th><th>{t('hq.col.due')}</th><th>{t('hq.col.status')}</th>
              </tr></thead>
              <tbody>
                {shown.items.map((a) => (
                  <tr key={a.id} className="ib-click" onClick={() => navigate(`/cases/${a.case_id}`)}>
                    <td className="lat">{a.reference_no}</td>
                    <td>{a.site}</td>
                    <td>{t(`hq.action_type.${a.type}`)}</td>
                    <td className="ib-title">{a.description}</td>
                    <td>{a.department}</td>
                    <td className="lat">
                      {fmt(a.due_date)}
                      {a.late && <span className="ov-late"> · {t('hq.actions.late_by', { n: a.days_late })}</span>}
                    </td>
                    <td>
                      <span className={`ov-wk cp-ac-${a.closure_stage}`}>{t(`hq.closure.${a.closure_stage}`)}</span>
                      {a.closed_at && <small className="ov-muted lat"> {fmt(a.closed_at)}</small>}
                    </td>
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
