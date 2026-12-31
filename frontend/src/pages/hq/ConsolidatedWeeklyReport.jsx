import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import { Link, useNavigate, useParams } from 'react-router-dom'
import api from '../../services/api'
import ReportPath from './ReportPath'
import ExportButtons from './ExportButtons'
import { SitesBar } from './ConsolidatedWeekly'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'
import './Weekly.css'
import './Consolidated.css'

// التقرير الأسبوعي المجمّع (MOG-HSEQ-Weekly) — UC-63، FR-71 إلى FR-74
// الأقسام الآلية رمادية (من تقارير الحقول المعتمدة والبلاغات والجودة)، واليدوية بيضاء يكتبها الأخصائي في «الإعداد»
// القسم 12: حالات عدم المطابقة آليًا + أنشطة الجودة اللي يكتبها منسق الجودة (UC-51)
// العناوين حسب لغة الواجهة (rep.*)، وأسماء البنود تجي مترجمة من الخادم

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const PATH = ['Preparation', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'Closed']
const MANUAL = ['audit_notes', 'tripoli_activities', 'benghazi_activities', 'environment']

export default function ConsolidatedWeeklyReport() {
  const { id } = useParams()
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [res, setRes] = useState({ id: null, data: null })
  const [tab, setTab] = useState('report')
  const [draft, setDraft] = useState(null)
  const [saved, setSaved] = useState(true)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [ask, setAsk] = useState(null)     // 'late' | 'return' | 'quality'
  const [reminded, setReminded] = useState(false)

  const data = res.id === id ? res.data : null

  useEffect(() => {
    api.get(`/hq/consolidated-weekly/${id}`)
      .then((r) => { setRes({ id, data: r.data }); setDraft(r.data.manual); setSaved(true) })
      .catch(() => setRes({ id, data: false }))
  }, [id])

  if (data === false) return <div className="dash ov"><div className="ov-error">{t('hq.load_error')}</div></div>
  if (!data || !draft) return <div className="dash ov"><p className="dash-sub">{t('hq.loading')}</p></div>

  const a = data.auto
  const edit = data.can_edit
  const set = (k) => (e) => { setDraft({ ...draft, [k]: e.target.value }); setSaved(false) }

  const save = async () => {
    const body = Object.fromEntries(MANUAL.map((k) => [k, draft[k]]))
    await api.put(`/hq/consolidated-weekly/${id}`, body)
    setSaved(true)
  }

  const act = async (action, body = {}) => {
    setBusy(true); setError('')
    try {
      if (action === 'submit' && !saved) await save()
      await api.post(`/hq/consolidated-weekly/${id}/${action}`, body)
      navigate('/consolidated-weekly')
    } catch (e) {
      if (e.response?.data?.code === 'late_reason_required') setAsk('late')
      else setError(e.response?.data?.message || t('hq.load_error'))
    } finally {
      setBusy(false)
    }
  }

  const onSave = async () => {
    setBusy(true); setError('')
    try { await save() } catch (e) { setError(e.response?.data?.message || t('hq.load_error')) } finally { setBusy(false) }
  }

  return (
    <div className="dash ov">
      <Link to="/consolidated-weekly" className="cp-back">{t('hq.cw.back')}</Link>

      <div className="ov-head">
        <div>
          <h1 className="dash-hi lat">{data.reference_no}</h1>
          <p className="dash-sub">
            {t('hq.wk.week')} <b className="lat">{data.week}</b> · <span className="lat" dir="ltr">{fmt(data.from)} – {fmt(data.to)}</span>
            {' · '}<span className={`cw-stage cw-${data.stage}`}>{t(`hq.stage.${data.stage}`)}</span>
          </p>
        </div>
        <div className="cw-head-r">
          <SitesBar n={a.included.length} total={a.sites_total} />
          <div className="cw-exp">
            <ExportButtons refNo={data.reference_no} endpoint={`/hq/consolidated-weekly/${id}/export`} />
          </div>
        </div>
      </div>

      {data.return_reason && data.stage === 'Preparation' && (
        <div className="cw-note ret"><b>{t('hq.cw.returned')}:</b> {data.return_reason}</div>
      )}
      {a.missing.length > 0 && data.stage !== 'Closed' && (
        <div className="cw-note">
          <b>{t('hq.cw.missing_title')}</b> {a.missing.map((m) => m.name).join('، ')}
          <small>{t('hq.cw.missing_hint')}</small>
        </div>
      )}
      {data.late_reason && <div className="cw-note"><b>{t('hq.wk.late_reason')}:</b> {data.late_reason}</div>}

      <div className="cp-tabs" role="tablist">
        {['report', 'path'].map((x) => (
          <button key={x} role="tab" aria-selected={tab === x} className={tab === x ? 'on' : ''} onClick={() => setTab(x)}>
            {t(`hq.cw.tab_${x}`)}
          </button>
        ))}
      </div>

      {tab === 'path' && <ReportPath type="consolidated_weekly" id={id} path={PATH} url={`/hq/consolidated-weekly/${id}/path`} />}

      {tab === 'report' && (
        <div className="cw-doc">
          <p className="cw-legend"><i className="auto" />{t('hq.cw.auto')} <i />{t('hq.cw.manual')}</p>

          {/* 1) HSE Statistics */}
          <Section no="1" title={t('rep.s1')} auto>
            <h4>1.1 {t('rep.s1_1')}</h4>
            <div className="cw-3">
              <Mini title={t('rep.incidents')} rows={a.statistics.incidents} />
              <Mini title={t('rep.accidents')} rows={a.statistics.accidents} />
              <Mini title={t('rep.observations')} rows={a.statistics.observations} />
            </div>
            <p className="cw-lti">
              {t('rep.days_since')} <b className="lat">{a.statistics.days_since_lti ?? '—'}</b> · {t('rep.last_lti')} <b className="lat">{a.statistics.last_lti ? fmt(a.statistics.last_lti) : t('rep.nil')}</b>
              {' · '}{t('rep.lti_year', { year: String(data.to).slice(0, 4) })} <b className="lat">{a.statistics.lti_year}</b>
            </p>
            <h4>1.2 {t('rep.s1_2')}</h4>
            <Grid table={a.health[0]} total />
            <h4>1.3 {t('rep.s1_3')}</h4>
            <Row rows={a.environment.map((r) => ({ label: r.label, value: r.value ?? '—' }))} />
            <h4>1.4 {t('rep.s1_4')}</h4>
            <Row rows={a.drills[0].rows.map((r) => ({ label: r.label, value: r.total }))} />
            <h4>1.5 {t('rep.s1_5')} <small>{t('rep.s1_5_sub')}</small></h4>
            {a.training.length === 0 ? <Nil /> : (
              <table className="cw-t">
                <thead><tr><th>{t('rep.site')}</th><th>{t('rep.safety')}</th><th>{t('rep.environment')}</th><th>{t('rep.health')}</th></tr></thead>
                <tbody>{a.training.map((r) => (
                  <tr key={r.code}><td>{r.site}</td>
                    {['safety', 'environment', 'health'].map((d) => <td key={d} className="lat">{r[d].attendees}P / {r[d].hours}H</td>)}
                  </tr>
                ))}</tbody>
              </table>
            )}
          </Section>

          {/* 2) Audits */}
          <Section no="2" title={t('rep.s2')} auto>
            {a.audits.audits.length === 0 ? <Nil /> : (
              <table className="cw-t">
                <thead><tr><th>{t('rep.ref')}</th><th>{t('rep.site')}</th><th>{t('rep.type')}</th><th>{t('rep.topic')}</th><th>{t('rep.date')}</th><th>{t('rep.nc')}</th></tr></thead>
                <tbody>{a.audits.audits.map((x) => (
                  <tr key={x.reference_no}><td className="lat">{x.reference_no}</td><td>{x.site}</td><td>{x.type}</td>
                    <td>{x.topic}</td><td className="lat">{fmt(x.audit_date)}</td><td className="lat">{x.nonconformities}</td></tr>
                ))}</tbody>
              </table>
            )}
            <Manual label={t('hq.cw.audit_notes')} value={draft.audit_notes} onChange={set('audit_notes')} edit={edit} />
          </Section>

          {/* 3) Certification */}
          <Section no="3" title={t('rep.s3')} auto>
            <Row rows={a.certificates[0].rows.map((r) => ({ label: r.label, value: r.total }))} />
          </Section>

          {/* 4–9) أنشطة الحقول */}
          {a.sites.map((s) => (
            <Section key={s.code} no={s.no} title={s.site} auto>
              {!s.included ? <p className="cw-missing">{t('hq.cw.site_missing')}</p>
                : s.parts.length === 0 ? <Nil /> : s.parts.map((p) => (
                  <div key={p.label} className="cw-part"><h5>{p.label}</h5><Lines text={p.text} /></div>
                ))}
            </Section>
          ))}

          {/* 10 / 11) يدوي */}
          <Section no="10" title={t('rep.s10')}>
            <Manual value={draft.tripoli_activities} onChange={set('tripoli_activities')} edit={edit} />
          </Section>
          <Section no="11" title={t('rep.s11')}>
            <Manual value={draft.benghazi_activities} onChange={set('benghazi_activities')} edit={edit} />
          </Section>

          {/* 12) الجودة */}
          <Section no="12" title={t('rep.s12')} auto>
            <h5>{t('hq.cw.ncs')}</h5>
            {a.nonconformities.length === 0 ? <Nil /> : (
              <ul className="cw-lines">{a.nonconformities.map((n) => (
                <li key={n.reference_no}><b className="lat">{n.reference_no}</b> · {n.site} · {n.title}</li>
              ))}</ul>
            )}
            <h5>{t('hq.cw.quality_acts')}</h5>
            {data.manual.quality_activities ? <Lines text={data.manual.quality_activities} /> : <Nil />}
            <small className="cw-by">{t('hq.cw.quality_by')}</small>
          </Section>

          {/* 13) يدوي */}
          <Section no="13" title={t('rep.s13')}>
            <Manual value={draft.environment} onChange={set('environment')} edit={edit} />
          </Section>

          {/* 14) الحوادث */}
          <Section no="14" title={t('rep.s14')} auto>
            {a.incidents.length === 0 ? <Nil /> : a.incidents.map((g) => (
              <div key={g.code} className="cw-part">
                <h5>{g.site}</h5>
                <ul className="cw-lines">{g.items.map((x) => (
                  <li key={x.reference_no}>{t('rep.on')} <span className="lat">{fmt(x.date)}{x.time ? ` ${x.time}` : ''}</span> — <b>{x.title}</b>{x.description ? `: ${x.description}` : ''}</li>
                ))}</ul>
              </div>
            ))}
          </Section>
        </div>
      )}

      {/* الأزرار */}
      {(edit || data.mine) && data.stage !== 'Closed' && (
        <div className="ca-bar cw-bar">
          {edit ? (
            <>
              <button className="ca-btn ca-main" disabled={busy}
                onClick={() => (data.manual.quality_activities.trim() ? act('submit') : setAsk('quality'))}>{t('hq.cw.submit')}</button>
              <button className="ca-btn" disabled={busy || saved} onClick={onSave}>{saved ? t('hq.cw.saved') : t('hq.cw.save')}</button>
            </>
          ) : (
            <>
              <button className="ca-btn ca-main" disabled={busy} onClick={() => act(data.stage === 'ManagerApproval' ? 'approve' : 'forward')}>
                {data.stage === 'ManagerApproval' ? t('hq.act.approve') : t('hq.act.forward')}
              </button>
              <button className="ca-btn ca-back" disabled={busy} onClick={() => setAsk('return')}>{t('hq.act.return')}</button>
            </>
          )}
          {error && !ask && <span className="ca-error">{error}</span>}
        </div>
      )}

      {ask === 'quality' && createPortal(
        <QualityMissing busy={busy} reminded={reminded} error={error}
          onClose={() => { setAsk(null); setError('') }}
          onRemind={async () => {
            setBusy(true); setError('')
            try { await api.post(`/hq/consolidated-weekly/${id}/remind-quality`); setReminded(true) }
            catch (e) { setError(e.response?.data?.message || t('hq.load_error')) }
            finally { setBusy(false) }
          }}
          onSend={() => { setAsk(null); act('submit') }} />,
        document.body,
      )}

      {(ask === 'late' || ask === 'return') && createPortal(
        <ReasonBox kind={ask} stage={data.stage} busy={busy} error={error}
          onClose={() => { setAsk(null); setError('') }}
          onSend={(text) => (ask === 'late' ? act('submit', { late_reason: text }) : act('return', { reason: text }))} />,
        document.body,
      )}
    </div>
  )
}

function Section({ no, title, auto = false, children }) {
  return (
    <section className={`card cw-sec ${auto ? 'auto' : ''}`}>
      <h3><span className="lat">{no})</span> {title}</h3>
      {children}
    </section>
  )
}

function Nil() {
  const { t } = useTranslation()
  return <p className="cw-nil">{t('rep.nil')}</p>
}

function Lines({ text }) {
  const lines = String(text || '').split('\n').map((l) => l.trim()).filter(Boolean)
  if (lines.length === 0) return <Nil />
  return <ul className="cw-lines">{lines.map((l, i) => <li key={i}>{l}</li>)}</ul>
}

function Manual({ label, value, onChange, edit }) {
  const { t } = useTranslation()
  return (
    <div className="cw-manual">
      {label && <h5>{label}</h5>}
      {edit
        ? <textarea className="ca-text" rows={5} value={value || ''} onChange={onChange} placeholder={t('rep.one_line')} />
        : <Lines text={value} />}
    </div>
  )
}

function Mini({ title, rows }) {
  const { t } = useTranslation()
  return (
    <div className="cw-mini">
      <h5>{title}</h5>
      {rows.map((r) => <div key={r.key}><span>{r.label}</span><b className="lat">{r.value ? String(r.value).padStart(2, '0') : t('rep.nil')}</b></div>)}
    </div>
  )
}

function Row({ rows }) {
  return (
    <div className="cw-row">
      {rows.map((r) => <div key={r.label}><span>{r.label}</span><b className="lat">{r.value}</b></div>)}
    </div>
  )
}

function Grid({ table, total }) {
  const { t } = useTranslation()
  const cols = Object.entries(table.cols)
  return (
    <table className="cw-t">
      <thead><tr><th /> {cols.map(([k, l]) => <th key={k}>{l}</th>)}{total && <th>{t('rep.total')}</th>}</tr></thead>
      <tbody>{table.rows.map((r) => (
        <tr key={r.key}><td>{r.label}</td>{cols.map(([k]) => <td key={k} className="lat">{r.values[k]}</td>)}{total && <td className="lat"><b>{r.total}</b></td>}</tr>
      ))}</tbody>
    </table>
  )
}

function ReasonBox({ kind, stage, busy, error, onClose, onSend }) {
  const { t } = useTranslation()
  const [text, setText] = useState('')
  const ok = text.trim() !== ''
  return (
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ca-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3>{kind === 'late' ? t('hq.cw.late_title') : t('hq.wk.return_title')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ca-body">
          <p className="ov-muted">{kind === 'late' ? t('hq.cw.late_hint') : t(`hq.cw.return_to.${stage}`)}</p>
          <textarea className="ca-text" rows={4} maxLength={2000} autoFocus value={text}
            onChange={(e) => setText(e.target.value)} placeholder={kind === 'late' ? '' : t('hq.act.reason_ph')} />
          {error && <div className="ca-error">{error}</div>}
          <div className="ca-row">
            <button className={`ca-btn ${kind === 'late' ? 'ca-main' : 'ca-back'}`} disabled={busy || !ok} onClick={() => onSend(text.trim())}>
              {kind === 'late' ? t('hq.cw.submit') : t('hq.act.return_send')}
            </button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>
  )
}

// قبل الإرسال: أنشطة الجودة (القسم 12) فاضية ← تذكير منسق الجودة، أو الإرسال بدونها (تظهر «لا يوجد»)
function QualityMissing({ busy, reminded, error, onClose, onRemind, onSend }) {
  const { t } = useTranslation()
  return (
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ca-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3>⚠️ {t('hq.cw.qm_title')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ca-body">
          <p className="ov-muted">{t('hq.cw.qm_text')}</p>
          {reminded && <p className="cw-ok">✓ {t('hq.cw.qm_sent')}</p>}
          {error && <div className="ca-error">{error}</div>}
          <div className="ca-row">
            <button className="ca-btn ca-main" disabled={busy || reminded} onClick={onRemind}>{t('hq.cw.qm_remind')}</button>
            <button className="ca-btn" disabled={busy} onClick={onSend}>{t('hq.cw.qm_send')}</button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>
  )
}