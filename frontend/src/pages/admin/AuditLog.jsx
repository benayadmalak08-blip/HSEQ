import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import './AuditLog.css'

// UC-27 وFR-129: سجل التدقيق للقراءة فقط، من الأحدث إلى الأقدم، مع البحث والتصفية

function fmtDate(s, lng) {
  const d = new Date(s)
  const loc = lng?.startsWith('en') ? 'en-GB' : 'ar-LY'
  return d.toLocaleDateString(loc, { day: '2-digit', month: '2-digit', year: 'numeric' }) +
    ' · ' + d.toLocaleTimeString(loc, { hour: '2-digit', minute: '2-digit' })
}

const I = {
  search: <><circle cx="11" cy="11" r="7" /><path d="M20 20l-4-4" /></>,
  prev: <path d="M15 6l-6 6 6 6" />,
  next: <path d="M9 6l6 6-6 6" />,
  gear: <><circle cx="12" cy="12" r="3" /><path d="M12 2v3M12 19v3M4.2 4.2l2.1 2.1M17.7 17.7l2.1 2.1M2 12h3M19 12h3M4.2 19.8l2.1-2.1M17.7 6.3l2.1-2.1" /></>,
}
const Ic = ({ n }) => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8"
    strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{I[n]}</svg>
)

export default function AuditLog() {
  const { t, i18n } = useTranslation()
  const [q, setQ] = useState('')
  const [kind, setKind] = useState('')
  const [from, setFrom] = useState('')
  const [to, setTo] = useState('')
  const [page, setPage] = useState(1)
  const [res, setRes] = useState(null) // null = جاري التحميل

  // البحث يستنى ثلث ثانية بعد آخر حرف قبل ما يسأل السيرفر
  const [qDelayed, setQDelayed] = useState('')
  useEffect(() => {
    const id = setTimeout(() => setQDelayed(q.trim()), 300)
    return () => clearTimeout(id)
  }, [q])

  // أي تغيير في البحث أو التصفية يرجعنا للصفحة الأولى
  useEffect(() => { setPage(1) }, [qDelayed, kind, from, to])

  useEffect(() => {
    let on = true
    setRes(null)
    const params = { page }
    if (qDelayed) params.q = qDelayed
    if (kind) params.kind = kind
    if (from) params.from = from
    if (to) params.to = to
    api.get('/admin/audit-logs', { params })
      .then((r) => on && setRes(r.data))
      .catch(() => on && setRes({ data: [], current_page: 1, last_page: 1, total: 0 }))
    return () => { on = false }
  }, [page, qDelayed, kind, from, to])

  const filtered = q || kind || from || to
  const clear = () => { setQ(''); setKind(''); setFrom(''); setTo('') }

  return (
    <div className="al">
      <header className="al-head">
        <div>
          <h1>{t('audit.title')}</h1>
          <p>{t('audit.sub')}</p>
        </div>
        {res && <span className="al-total">{t('audit.total', { n: res.total })}</span>}
      </header>

      {/* البحث والتصفية */}
      <div className="al-tools">
        <label className="al-search">
          <Ic n="search" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('audit.search')} />
        </label>
        <select value={kind} onChange={(e) => setKind(e.target.value)} aria-label={t('audit.kind')}>
          <option value="">{t('audit.all_kinds')}</option>
          <option value="manual">{t('audit.manual')}</option>
          <option value="auto">{t('audit.auto')}</option>
        </select>
        <label className="al-date">{t('audit.from')}
          <input type="date" value={from} max={to || undefined} onChange={(e) => setFrom(e.target.value)} />
        </label>
        <label className="al-date">{t('audit.to')}
          <input type="date" value={to} min={from || undefined} onChange={(e) => setTo(e.target.value)} />
        </label>
        {filtered && <button className="al-clear" onClick={clear}>{t('audit.clear')}</button>}
      </div>

      {/* الجدول: للقراءة فقط، ما فيهش أزرار تعديل ولا حذف */}
      <div className="al-card">
        <table className="al-table">
          <thead>
            <tr>
              <th>{t('audit.time')}</th>
              <th>{t('audit.actor')}</th>
              <th>{t('audit.action')}</th>
            </tr>
          </thead>
          <tbody>
            {res === null && [0, 1, 2, 3, 4, 5].map((i) => (
              <tr key={i} className="sk-row"><td colSpan={3}><span className="sk" /></td></tr>
            ))}
            {res?.data.length === 0 && (
              <tr><td colSpan={3} className="al-empty">{t(filtered ? 'audit.none_match' : 'audit.none')}</td></tr>
            )}
            {res?.data.map((l, i) => (
              <tr key={l.id} style={{ animationDelay: `${i * 15}ms` }}>
                <td className="al-time">{fmtDate(l.at, i18n.language)}</td>
                <td>
                  {l.is_automatic || !l.user_name ? (
                    <span className="al-sys"><Ic n="gear" />{t('audit.system')}</span>
                  ) : (
                    <div className="al-user">
                      <span className="al-av">{l.user_name.trim()[0]}</span>
                      <div>
                        <b>{l.user_name}</b>
                        <small>{l.employee_no}</small>
                      </div>
                    </div>
                  )}
                </td>
                <td className="al-desc">{l.description}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {/* الصفحات: 30 عملية في كل صفحة */}
      {res && res.last_page > 1 && (
        <nav className="al-pages">
          <button disabled={page <= 1} onClick={() => setPage((p) => p - 1)} aria-label={t('audit.newer')}>
            <Ic n="prev" />{t('audit.newer')}
          </button>
          <span>{t('audit.page', { p: res.current_page, n: res.last_page })}</span>
          <button disabled={page >= res.last_page} onClick={() => setPage((p) => p + 1)} aria-label={t('audit.older')}>
            {t('audit.older')}<Ic n="next" />
          </button>
        </nav>
      )}
    </div>
  )
}