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

// صفحة التقرير الأسبوعي في الإدارة: تبويبات التقرير والمسار والمحادثة (القسم 3.1)
// أقسام نموذج الشركة بترتيبها: الآلي رمادي واليدوي أبيض — للقراءة فقط
// وأزرار المراجعة لصاحب المرحلة (FR-52). العناوين حسب لغة الواجهة (rep.*)

const PATH = ['SiteReview', 'HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'Closed']
const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

export default function WeeklyReport() {
  const { id } = useParams()
  const navigate = useNavigate()
  const { t } = useTranslation()
  const [res, setRes] = useState({ id: null, data: null })
  const [tab, setTab] = useState('report')

  const r = res.id === id ? res.data : null

  useEffect(() => {
    api.get(`/hq/weekly-reports/${id}`)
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
  const tabs = ['report', 'path', 'chat']

  return (
    <div className="dash ov cp">
      <button className="cp-back" onClick={() => navigate(-1)}>{t('hq.back')}</button>

      <header className="cp-head">
        <div>
          <h1 className="dash-hi lat">{r.reference_no}</h1>
          <p className="dash-sub">
            {t('hq.wk.week')} <b className="lat">{r.week_no}</b> · <bdi className="lat" dir="ltr">{fmt(r.period_from)} – {fmt(r.period_to)}</bdi> · {r.site}
            {r.created_by && <> · {t('hq.wk.prepared_by')} {r.created_by}</>}
          </p>
        </div>
        <div className="cp-badges">
          <StageBadge stage={r.stage} />
          <ExportButtons type="weekly_report" id={r.id} refNo={r.reference_no} />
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

      <ReportActions type="weekly_report" report={r} back="/weekly" />

      <div className="cp-tabs" role="tablist">
        {tabs.map((k) => (
          <button key={k} role="tab" aria-selected={tab === k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>
            {k === 'report' ? t('hq.wk.tab_report') : t(`hq.tab.${k}`)}
          </button>
        ))}
      </div>

      {tab === 'report' && <ReportBody r={r} />}
      {tab === 'path' && <ReportPath type="weekly_report" id={r.id} path={PATH} />}
      {tab === 'chat' && <CaseChat type="weekly_report" id={r.id} />}
    </div>
  )
}

// ===== التقرير: أقسام MOG-HSEQ-Weekly بأرقامها =====
function ReportBody({ r }) {
  const { t } = useTranslation()
  const s = r.auto.statistics
  const manual = Object.fromEntries(r.schema.sections.map((x) => [x.no, x]))

  return (
    <div className="wk-body">
      <p className="ov-muted wk-note"><i className="wk-dot wk-auto" />{t('hq.wk.auto_note')}</p>

      {/* 1. الإحصائيات (آلي) */}
      <Section no={1} title={t('rep.w1')} auto>
        <div className="wk-3">
          <List title={t('rep.incidents')} items={s.incidents} />
          <List title={t('rep.accidents')} items={s.accidents} />
          <List title={t('rep.observations_t')} items={s.observations} />
        </div>
      </Section>

      {manual[2] && <Manual sec={manual[2]} data={r.manual[manual[2].key]} />}

      {/* 3. البيئة (آلي) */}
      <Section no={3} title={t('rep.w3')} auto>
        <List items={r.auto.environment} />
      </Section>

      {[4, 5, 6, 7].map((n) => manual[n] && <Manual key={n} sec={manual[n]} data={r.manual[manual[n].key]} />)}

      {/* 8. المعدات خارج الخدمة */}
      <Section no={8} title={t('rep.w8')}>
        {r.equipment.length === 0 ? <div className="ov-muted">{t('hq.none')}</div> : (
          <table className="ov-table wk-t">
            <thead><tr><th>{t('rep.description')}</th><th>{t('rep.date')}</th><th>{t('rep.remarks')}</th></tr></thead>
            <tbody>
              {r.equipment.map((e) => (
                <tr key={e.id}><td className="cp-wrap">{e.description}</td><td className="lat">{fmt(e.out_of_service_date)}</td><td className="cp-wrap">{e.remarks}</td></tr>
              ))}
            </tbody>
          </table>
        )}
      </Section>

      {/* 9. الأنشطة */}
      <Section no={9} title={t('rep.w9')}>
        {r.schema.activity_parts.map((p) => (
          <div key={p.key} className="wk-act">
            <b>{p.label}</b>
            <p>{r.activities[p.key] || '—'}</p>
          </div>
        ))}
      </Section>

      {/* 10. ملخص الحوادث (آلي) */}
      <Section no={10} title={t('rep.w10')} auto>
        {r.auto.incidents_brief.length === 0 ? <div className="ov-muted">{t('hq.none')}</div> : (
          <table className="ov-table wk-t">
            <thead><tr><th>{t('rep.no')}</th><th>{t('rep.type')}</th><th>{t('rep.date')}</th><th>{t('rep.title')}</th><th>{t('rep.description')}</th></tr></thead>
            <tbody>
              {r.auto.incidents_brief.map((b) => (
                <tr key={b.reference_no}>
                  <td className="lat">{b.reference_no}</td><td className="lat">{b.type}</td>
                  <td className="lat">{fmt(b.date)} {b.time}</td><td>{b.title}</td><td className="cp-wrap">{b.description}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Section>
    </div>
  )
}

function Section({ no, title, auto, children }) {
  const { t } = useTranslation()
  return (
    <section className={`card wk-sec ${auto ? 'wk-auto-sec' : ''}`}>
      <h2 className="card-h wk-sec-h">
        <span><span className="lat">{no}.</span> {title}</span>
        {auto && <span className="wk-auto-tag">{t('hq.wk.auto')}</span>}
      </h2>
      {children}
    </section>
  )
}

function List({ title, items }) {
  return (
    <div>
      {title && <h3 className="wk-h3">{title}</h3>}
      <dl className="wk-list">
        {items.map((x) => (
          <div key={x.key}><dt>{x.label}</dt><dd className="lat">{x.value ?? '—'}</dd></div>
        ))}
      </dl>
    </div>
  )
}

// قسم يدوي: جدول أو أكثر بصفوف وأعمدة نموذج الشركة
function Manual({ sec, data }) {
  const { t } = useTranslation()
  return (
    <Section no={sec.no} title={sec.title}>
      {sec.tables.map((tb) => {
        const rows = data?.[tb.key] || {}
        const colTotal = (c) => tb.rows.reduce((sum, row) => sum + (Number(rows[row.key]?.[c.key]) || 0), 0)
        return (
          <div key={tb.key} className="wk-tb">
            {tb.title && <h3 className="wk-h3">{tb.title}</h3>}
            <table className="ov-table wk-t">
              <thead><tr>
                <th />
                {tb.cols.map((c) => <th key={c.key}>{c.label}</th>)}
                {tb.row_total && <th>{t('rep.total')}</th>}
              </tr></thead>
              <tbody>
                {tb.rows.map((row) => {
                  const v = rows[row.key] || {}
                  return (
                    <tr key={row.key}>
                      <td>{row.label}</td>
                      {tb.cols.map((c) => <td key={c.key} className="lat">{v[c.key] ?? 0}</td>)}
                      {tb.row_total && <td className="lat wk-tot">{tb.cols.reduce((a, c) => a + (Number(v[c.key]) || 0), 0)}</td>}
                    </tr>
                  )
                })}
                {tb.col_total && (
                  <tr className="wk-tot">
                    <td>{t('rep.total')}</td>
                    {tb.cols.map((c) => <td key={c.key} className="lat">{colTotal(c)}</td>)}
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        )
      })}
    </Section>
  )
}