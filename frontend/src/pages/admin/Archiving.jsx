import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import './Users.css'
import './Archiving.css'

// UC-60 / FR-127: متابعة الأرشفة السنوية (مدير النظام) — للعرض بس
// موعد الأرشفة القادمة، ونتيجة آخر أرشفة (التاريخ والعدد)، والمنتظر، وسجل الأرشفات

function fmt(s, lng, time = true) {
  if (!s) return '—'
  const d = new Date(String(s).replace(' ', 'T'))
  const loc = lng?.startsWith('en') ? 'en-GB' : 'ar-LY'
  const date = d.toLocaleDateString(loc, { day: '2-digit', month: '2-digit', year: 'numeric' })
  return time ? `${date} · ${d.toLocaleTimeString(loc, { hour: '2-digit', minute: '2-digit' })}` : date
}

export default function Archiving() {
  const { t, i18n } = useTranslation()
  const [d, setD] = useState(null)   // null = جاري التحميل، false = خطأ

  useEffect(() => {
    api.get('/admin/archiving').then((r) => setD(r.data)).catch(() => setD(false))
  }, [])

  if (d === false) return <div className="us"><div className="ar-error">{t('archiving.error')}</div></div>
  if (!d) return <div className="us"><p className="ar-muted">{t('archiving.loading')}</p></div>

  const days = d.days_left
  const parts = (x) => [
    ['cases', x.cases], ['weekly_reports', x.weekly_reports], ['monthly_reports', x.monthly_reports],
  ]

  return (
    <div className="us">
      <header className="us-head">
        <div>
          <h1>{t('archiving.title')}</h1>
          <p>{t('archiving.sub')}</p>
        </div>
      </header>

      <div className="ar-cards">
        {/* الأرشفة القادمة */}
        <section className="ar-card">
          <span className="ar-k">{t('archiving.next')}</span>
          <b className="ar-big lat">{fmt(d.next_run, i18n.language, false)}</b>
          <small>{days === 0 ? t('archiving.today') : t('archiving.in_days', { n: days })} · <span className="lat">00:10</span></small>
        </section>

        {/* المنتظر */}
        <section className="ar-card">
          <span className="ar-k">{t('archiving.waiting', { y: d.next_year })}</span>
          <b className="ar-big lat">{d.waiting.total}</b>
          <ul className="ar-parts">
            {parts(d.waiting).map(([k, n]) => <li key={k}><span>{t(`archiving.t.${k}`)}</span><b className="lat">{n}</b></li>)}
          </ul>
        </section>

        {/* آخر أرشفة — 2أ: ما صارتش بعد */}
        <section className={`ar-card ${d.last ? 'ok' : 'none'}`}>
          <span className="ar-k">{t('archiving.last')}</span>
          {d.last ? (
            <>
              <b className="ar-big lat">{d.last.total}</b>
              <small>{t('archiving.moved_on', { y: d.last.year })} <span className="lat">{fmt(d.last.ran_at, i18n.language)}</span></small>
              <span className={`ar-tag ${d.last.automatic ? 'auto' : ''}`}>{d.last.automatic ? t('archiving.auto') : t('archiving.manual')}</span>
            </>
          ) : (
            <p className="ar-none">{t('archiving.never')}</p>
          )}
        </section>
      </div>

      <div className="ar-info">
        <b>{t('archiving.how_title')}</b>
        <ul>
          <li>{t('archiving.how_1')}</li>
          <li>{t('archiving.how_2')}</li>
          <li>{t('archiving.how_3')}</li>
        </ul>
      </div>

      {/* سجل الأرشفات */}
      <h2 className="ar-h2">{t('archiving.history')}</h2>
      <div className="us-card">
        <table className="us-table ar-table">
          <thead>
            <tr>
              <th>{t('archiving.col_date')}</th>
              <th>{t('archiving.col_year')}</th>
              <th>{t('archiving.t.cases')}</th>
              <th>{t('archiving.t.weekly_reports')}</th>
              <th>{t('archiving.t.monthly_reports')}</th>
              <th>{t('archiving.col_total')}</th>
              <th>{t('archiving.col_how')}</th>
            </tr>
          </thead>
          <tbody>
            {d.history.length === 0 && <tr><td colSpan={7} className="us-empty">{t('archiving.never')}</td></tr>}
            {d.history.map((r) => (
              <tr key={r.ran_at}>
                <td className="lat">{fmt(r.ran_at, i18n.language)}</td>
                <td className="lat">{r.year}</td>
                <td className="lat">{r.cases ?? '—'}</td>
                <td className="lat">{r.weekly_reports ?? '—'}</td>
                <td className="lat">{r.monthly_reports ?? '—'}</td>
                <td className="lat"><b>{r.total}</b></td>
                <td>{r.automatic ? t('archiving.auto') : t('archiving.manual')}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}