import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import { StageBadge } from './Overview'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './Weekly.css'

// UC-29 / FR-54: جدول حالة التقارير الأسبوعية — الحقول × الأسابيع
// FR-69: وتحته قائمة التقارير اللي في مسار الإدارة الآن
// الخانة اللي فيها تقرير وصل الإدارة، والسطر في القائمة، يفتحوا صفحة التقرير

const WEEKS = [4, 8, 12]
const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const dm = (d) => (d ? String(d).slice(5, 10).split('-').reverse().join('/') : '')

export default function Weekly() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [weeks, setWeeks] = useState(8)
  const [res, setRes] = useState({ key: null, data: null })

  const data = res.key === weeks ? res.data : null

  useEffect(() => {
    api.get('/hq/weekly', { params: { weeks } })
      .then((r) => setRes({ key: weeks, data: r.data }))
      .catch(() => setRes({ key: weeks, data: false }))
  }, [weeks])

  const shown = res.data || null
  const open = (id) => id && navigate(`/weekly-reports/${id}`)

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.wk.title')}</h1>
          <p className="dash-sub">{t('hq.wk.sub')}</p>
        </div>
        <div className="ov-seg" role="group" aria-label={t('hq.wk.weeks')}>
          {WEEKS.map((n) => (
            <button key={n} className={weeks === n ? 'on' : ''} aria-pressed={weeks === n} onClick={() => setWeeks(n)}>
              {t('hq.wk.last_n', { n })}
            </button>
          ))}
        </div>
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}
      {!shown && data === null && <div className="ov-muted">{t('hq.loading')}</div>}

      {shown && (
        <>
          {/* مفتاح الألوان */}
          <div className="wk-legend">
            {['approved', 'in_stage', 'site', 'late', 'not_sent'].map((s) => (
              <span key={s}><i className={`wk-dot wk-${s}`} />{t(`hq.wk.st.${s}`)}</span>
            ))}
          </div>

          {/* الجدول: الحقول × الأسابيع */}
          <section className={`card ib-card ${data === null ? 'ib-loading' : ''}`}>
            <div className="ov-table-wrap">
              <table className="ov-table wk-grid">
                <thead>
                  <tr>
                    <th>{t('hq.col.site')}</th>
                    {shown.weeks.map((w) => (
                      <th key={w.from} className="wk-th">
                        <b className="lat">W{String(w.no).padStart(2, '0')}</b>
                        <small className="lat" dir="ltr">{dm(w.from)}–{dm(w.to)}</small>
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {shown.grid.map((g) => (
                    <tr key={g.code}>
                      <td className="wk-sitename">{g.name}</td>
                      {g.cells.map((c) => (
                        <td key={c.from} className="wk-td">
                          <button
                            className={`wk-cell wk-${c.status} ${c.id ? 'go' : ''}`}
                            disabled={!c.id}
                            onClick={() => open(c.id)}
                            title={c.ref || ''}
                          >
                            {c.status === 'in_stage' ? t(`hq.stage.${c.stage}`) : t(`hq.wk.st.${c.status}`)}
                            {c.returned && <small> · {t('hq.returned')}</small>}
                          </button>
                        </td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>

          {/* FR-69: التقارير في المسار */}
          <h2 className="wk-h2">{t('hq.wk.pipeline')} ({shown.pipeline.length})</h2>
          <section className="card ib-card">
            {shown.pipeline.length === 0 ? (
              <div className="ov-empty ib-empty">{t('hq.wk.pipeline_empty')}</div>
            ) : (
              <div className="ov-table-wrap">
                <table className="ov-table">
                  <thead><tr>
                    <th>{t('hq.col.ref')}</th><th>{t('hq.col.site')}</th><th>{t('hq.wk.period')}</th>
                    <th>{t('hq.col.stage')}</th><th>{t('hq.col.arrived')}</th>
                  </tr></thead>
                  <tbody>
                    {shown.pipeline.map((r) => (
                      <tr key={r.id} className="ib-click" onClick={() => open(r.id)}>
                        <td className="lat">{r.reference_no}</td>
                        <td>{r.site}</td>
                        <td className="lat"><bdi dir="ltr">{fmt(r.from)} – {fmt(r.to)}</bdi></td>
                        <td><StageBadge stage={r.stage} /></td>
                        <td className="lat">{r.arrived_at ? fmt(r.arrived_at) : '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </section>
        </>
      )}
    </div>
  )
}
