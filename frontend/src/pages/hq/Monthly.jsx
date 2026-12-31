import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import { StageBadge } from './Overview'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './Weekly.css'

// التقارير الشهرية في الإدارة: جدول الحقول × الأشهر بحالة التقرير الشهري لكل حقل (FR-54)
// FR-69: وتحته قائمة التقارير الشهرية اللي في مسار الإدارة الآن
// الخانة اللي فيها تقرير وصل الإدارة، والسطر في القائمة، يفتحوا صفحة التقرير

const MONTHS = [3, 6, 12]
const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const ym = (m) => (m ? `${m.slice(5, 7)}/${m.slice(0, 4)}` : '—')

export default function Monthly() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [months, setMonths] = useState(6)
  const [res, setRes] = useState({ key: null, data: null })

  const data = res.key === months ? res.data : null

  useEffect(() => {
    api.get('/hq/monthly', { params: { months } })
      .then((r) => setRes({ key: months, data: r.data }))
      .catch(() => setRes({ key: months, data: false }))
  }, [months])

  const shown = res.data || null
  const open = (id) => id && navigate(`/monthly-reports/${id}`)

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.mo.title')}</h1>
          <p className="dash-sub">{t('hq.mo.sub')}</p>
        </div>
        <div className="ov-seg" role="group" aria-label={t('hq.mo.months')}>
          {MONTHS.map((n) => (
            <button key={n} className={months === n ? 'on' : ''} aria-pressed={months === n} onClick={() => setMonths(n)}>
              {t('hq.mo.last_n', { n })}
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
                    {shown.months.map((m) => (
                      <th key={m.month} className="wk-th">
                        <b className="lat" dir="ltr">{ym(m.month)}</b>
                        <small className="lat">{t('hq.mo.due')} {fmt(m.due).slice(0, 5)}</small>
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {shown.grid.map((g) => (
                    <tr key={g.code}>
                      <td className="wk-sitename">{g.name}</td>
                      {g.cells.map((c) => (
                        <td key={c.month} className="wk-td">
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
          <h2 className="wk-h2">{t('hq.mo.pipeline')} ({shown.pipeline.length})</h2>
          <section className="card ib-card">
            {shown.pipeline.length === 0 ? (
              <div className="ov-empty ib-empty">{t('hq.mo.pipeline_empty')}</div>
            ) : (
              <div className="ov-table-wrap">
                <table className="ov-table">
                  <thead><tr>
                    <th>{t('hq.col.ref')}</th><th>{t('hq.col.site')}</th><th>{t('hq.mo.month')}</th>
                    <th>{t('hq.col.stage')}</th><th>{t('hq.col.arrived')}</th>
                  </tr></thead>
                  <tbody>
                    {shown.pipeline.map((r) => (
                      <tr key={r.id} className="ib-click" onClick={() => open(r.id)}>
                        <td className="lat">{r.reference_no}</td>
                        <td>{r.site}</td>
                        <td className="lat"><bdi dir="ltr">{ym(r.month)}</bdi></td>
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

