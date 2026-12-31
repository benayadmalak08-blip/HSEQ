import { useEffect, useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import { StageBadge } from './Overview'
import CaseChat from './CaseChat'
import ReportActions from './ReportActions'
import ExportButtons from './ExportButtons'
import ReportPath from './ReportPath'
import '../Dashboard.css'
import './Overview.css'
import './CasePage.css'
import './Weekly.css'

// صفحة التقرير الشهري في الإدارة: تبويبات التقرير والمسار والمحادثة
// البنود بترتيب ملف Site HSE Monthly Figures، وجنب كل بند مصدره:
// أسبوعي (من التقارير الأسبوعية المعتمدة)، ويدوي، وبلاغات، ومحسوب — للقراءة فقط
// وأزرار المراجعة لصاحب المرحلة (FR-52)، والتصدير Word و PDF (UC-18). العناوين حسب لغة الواجهة

const PATH = ['SiteReview', 'HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'Closed']
const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const ym = (m) => (m ? `${m.slice(5, 7)}/${m.slice(0, 4)}` : '—')
const num = (v) => (v === null || v === undefined ? '—' : Number(v).toLocaleString('en-US', { maximumFractionDigits: 2 }))

export default function MonthlyReport() {
  const { id } = useParams()
  const navigate = useNavigate()
  const { t } = useTranslation()
  const [res, setRes] = useState({ id: null, data: null })
  const [tab, setTab] = useState('report')

  const r = res.id === id ? res.data : null

  useEffect(() => {
    api.get(`/hq/monthly-reports/${id}`)
      .then((x) => setRes({ id, data: x.data }))
      .catch(() => setRes({ id, data: false }))
  }, [id])

  if (r === null) return <div className="dash ov"><div className="ov-muted">{t('hq.loading')}</div></div>
  if (r === false) {
    return (
      <div className="dash ov">
        <button className="cp-back" onClick={() => navigate(-1)}>{t('hq.back')}</button>
        <div className="ov-error">{t('hq.wk.not_found')}</div>
      </div>
    )
  }

  const at = PATH.indexOf(r.stage)

  return (
    <div className="dash ov cp">
      <button className="cp-back" onClick={() => navigate(-1)}>{t('hq.back')}</button>

      <header className="cp-head">
        <div>
          <h1 className="dash-hi lat">{r.reference_no}</h1>
          <p className="dash-sub">
            {t('hq.mo.month')} <bdi className="lat" dir="ltr">{ym(r.month)}</bdi> · {r.site}
            {r.created_by && <> · {t('hq.wk.prepared_by')} {r.created_by}</>}
          </p>
        </div>
        <div className="cp-badges">
          <StageBadge stage={r.stage} />
          <ExportButtons type="monthly_report" id={r.id} refNo={r.reference_no} />
        </div>
      </header>

      <ol className="cp-steps wk-steps" aria-label={t('hq.tab.path')}>
        {PATH.map((s, i) => (
          <li key={s} className={i < at ? 'done' : i === at ? 'now' : ''}>
            <span className="cp-dot lat">{i < at ? '✓' : i + 1}</span>
            <span className="cp-step-txt">{s === 'Closed' ? t('hq.wk.st.approved') : t(`hq.stage.${s}`)}</span>
          </li>
        ))}
      </ol>

      {r.return_reason && <div className="cp-returned"><b>{t('hq.returned')}</b> — {r.return_reason}</div>}
      {r.late_reason && <p className="ov-muted cp-claim">{t('hq.wk.late_reason')}: {r.late_reason}</p>}

      <ReportActions type="monthly_report" report={r} back="/monthly" />

      <div className="cp-tabs" role="tablist">
        {['report', 'path', 'chat'].map((k) => (
          <button key={k} role="tab" aria-selected={tab === k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>
            {k === 'report' ? t('hq.wk.tab_report') : t(`hq.tab.${k}`)}
          </button>
        ))}
      </div>

      {tab === 'report' && <MonthlyBody r={r} />}
      {tab === 'path' && <ReportPath type="monthly_report" id={r.id} path={PATH} />}
      {tab === 'chat' && <CaseChat type="monthly_report" id={r.id} />}
    </div>
  )
}

function MonthlyBody({ r }) {
  const { t } = useTranslation()
  const reasons = r.flag_reasons || {}

  return (
    <div className="wk-body">
      <div className="cp-grid">
        <section className="card cp-sec">
          <h2 className="card-h">{t('hq.mo.activities')}</h2>
          <p className="mo-txt">{r.activities_summary || '—'}</p>
        </section>
        <section className="card cp-sec">
          <h2 className="card-h">{t('hq.mo.pending')}</h2>
          <p className="mo-txt">{r.pending_issues || '—'}</p>
        </section>
      </div>

      {/* الأسابيع اللي دخلت أرقامها في الشهري (FR-59) */}
      <section className="card cp-sec">
        <h2 className="card-h">{t('hq.mo.weeks')}</h2>
        <div className="mo-weeks">
          {r.weeks.map((w) => (
            <span key={w.period_from} className={`ov-wk ${w.approved ? 'cp-ac-Closed' : ''}`}>
              <bdi className="lat" dir="ltr">{fmt(w.period_from).slice(0, 5)}–{fmt(w.period_to).slice(0, 5)}</bdi>
              {' · '}{w.approved ? t('hq.wk.st.approved') : w.stage ? t(`hq.stage.${w.stage}`) : t('hq.wk.st.not_sent')}
            </span>
          ))}
        </div>
      </section>

      {/* البنود بقيمها ومصدرها */}
      <section className="card wk-sec">
        <h2 className="card-h wk-sec-h">
          <span>{t('rep.f3')}</span>
          <span className="mo-legend">
            {['W', 'M', 'R', 'C'].map((s) => <span key={s} className={`mo-src mo-${s}`}>{t(`hq.mo.src.${s}`)}</span>)}
          </span>
        </h2>
        <div className="mo-groups">
          {r.schema.map((g) => (
            <div key={g.key} className="mo-group">
              <h3 className="wk-h3">{g.title}</h3>
              <dl className="wk-list">
                {g.rows.map((row) => {
                  const k = `${g.key}.${row.key}`
                  return (
                    <div key={k} className={r.flags[k] ? 'mo-flag' : ''}>
                      <dt>{row.label}</dt>
                      <dd className="lat">
                        {num(r.values[k])}
                        <span className={`mo-src mo-${row.source}`} title={t(`hq.mo.src.${row.source}`)}>{row.source}</span>
                      </dd>
                    </div>
                  )
                })}
              </dl>
            </div>
          ))}
        </div>
      </section>

      {/* FR-63: تبرير الأرقام اللافتة */}
      {Object.keys(r.flags).length > 0 && (
        <section className="card cp-sec">
          <h2 className="card-h">{t('hq.mo.flags')}</h2>
          <ul className="mo-flags">
            {Object.entries(r.flags).map(([k, code]) => (
              <li key={k}>
                <b className="lat" dir="ltr">{k}</b> — {t(`hq.mo.flag.${code}`)}
                {reasons[k] && <div className="ov-muted">{t('hq.mo.reason')}: {reasons[k]}</div>}
              </li>
            ))}
          </ul>
        </section>
      )}

      {/* حوادث الشهر */}
      <section className="card wk-sec wk-auto-sec">
        <h2 className="card-h wk-sec-h"><span>{t('rep.f4')}</span><span className="wk-auto-tag">{t('hq.wk.auto')}</span></h2>
        {r.brief.length === 0 ? <div className="ov-muted">{t('hq.none')}</div> : (
          <table className="ov-table wk-t">
            <thead><tr><th>{t('rep.no')}</th><th>{t('rep.type')}</th><th>{t('rep.date')}</th><th>{t('rep.title')}</th><th>{t('rep.description')}</th></tr></thead>
            <tbody>
              {r.brief.map((b) => (
                <tr key={b.reference_no}>
                  <td className="lat">{b.reference_no}</td><td className="lat">{b.type}</td>
                  <td className="lat">{fmt(b.date)} {b.time}</td><td>{b.title}</td><td className="cp-wrap">{b.description}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>
    </div>
  )
}