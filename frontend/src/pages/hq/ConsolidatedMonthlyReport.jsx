import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import { Link, useNavigate, useParams } from 'react-router-dom'
import api from '../../services/api'
import ReportPath from './ReportPath'
import ExportButtons from './ExportButtons'
import { SitesBar } from './ConsolidatedWeekly'
import { monthLabel } from './monthLabel'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'
import './Weekly.css'
import './Consolidated.css'

// التقرير الشهري المجمّع (HSEQ-MR) — 4 أقسام حسب نموذج الشركة
// 1 أنشطة كل حقل: يكتبها الأخصائي (تتعبّى أوّليًا من ملخص أنشطة تقرير الحقل الشهري) · 2–4 آلية
// العناوين حسب لغة الواجهة (rep.*)، وأسماء المناطق تجي مترجمة من الخادم

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const PATH = ['Preparation', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'Closed']
const pad = (v) => String(Number(v) || 0).padStart(2, '0')

export default function ConsolidatedMonthlyReport() {
  const { id } = useParams()
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [res, setRes] = useState({ id: null, data: null })
  const [tab, setTab] = useState('report')
  const [draft, setDraft] = useState(null)
  const [saved, setSaved] = useState(true)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [ask, setAsk] = useState(null)     // 'late' | 'return'

  const data = res.id === id ? res.data : null

  useEffect(() => {
    api.get(`/hq/consolidated-monthly/${id}`)
      .then((r) => {
        setRes({ id, data: r.data })
        setDraft(Object.fromEntries(r.data.areas.map((x) => [x.code, x.text])))
        setSaved(true)
      })
      .catch(() => setRes({ id, data: false }))
  }, [id])

  if (data === false) return <div className="dash ov"><div className="ov-error">{t('hq.load_error')}</div></div>
  if (!data || !draft) return <div className="dash ov"><p className="dash-sub">{t('hq.loading')}</p></div>

  const a = data.auto
  const edit = data.can_edit
  const setArea = (code, text) => { setDraft({ ...draft, [code]: text }); setSaved(false) }

  const save = async () => {
    await api.put(`/hq/consolidated-monthly/${id}`, { activities: draft })
    setSaved(true)
  }

  const act = async (action, body = {}) => {
    setBusy(true); setError('')
    try {
      if (action === 'submit' && !saved) await save()
      await api.post(`/hq/consolidated-monthly/${id}/${action}`, body)
      navigate('/consolidated-monthly')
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
      <Link to="/consolidated-monthly" className="cp-back">{t('hq.cm.back')}</Link>

      <div className="ov-head">
        <div>
          <h1 className="dash-hi lat">{data.reference_no}</h1>
          <p className="dash-sub">
            {monthLabel(data.month, i18n.language)} · <span className={`cw-stage cw-${data.stage}`}>{t(`hq.stage.${data.stage}`)}</span>
            {data.stage !== 'Closed' && <> · {t('hq.cm.due', { d: fmt(data.due_date) })}</>}
          </p>
        </div>
        <div className="cw-head-r">
          <SitesBar n={a.included.length} total={a.sites_total} />
          <div className="cw-exp">
            <ExportButtons refNo={data.reference_no} endpoint={`/hq/consolidated-monthly/${id}/export`} />
          </div>
        </div>
      </div>

      {data.return_reason && data.stage === 'Preparation' && (
        <div className="cw-note ret"><b>{t('hq.cw.returned')}:</b> {data.return_reason}</div>
      )}
      {a.missing.length > 0 && data.stage !== 'Closed' && (
        <div className="cw-note">
          <b>{t('hq.cw.missing_title')}</b> {a.missing.map((m) => m.name).join('، ')}
          <small>{t('hq.cm.missing_hint')}</small>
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

      {tab === 'path' && <ReportPath type="consolidated_monthly" id={id} path={PATH} url={`/hq/consolidated-monthly/${id}/path`} />}

      {tab === 'report' && (
        <div className="cw-doc">
          <p className="cw-legend"><i className="auto" />{t('hq.cw.auto')} <i />{t('hq.cw.manual')}</p>

          {/* 1) أنشطة كل حقل */}
          <section className="card cw-sec">
            <h3><span className="lat">1)</span> {t('rep.m1')}</h3>
            {data.areas.map((x) => {
              const fromSite = data.drafts?.[x.code] || ''
              return (
                <div key={x.code} className="cw-manual">
                  <h5 className="cm-area">
                    {x.area}
                    {edit && fromSite && fromSite !== draft[x.code] && (
                      <button className="cm-copy" onClick={() => setArea(x.code, fromSite)}>{t('hq.cm.copy_site')}</button>
                    )}
                  </h5>
                  {edit
                    ? <textarea className="ca-text" rows={4} value={draft[x.code] || ''} onChange={(e) => setArea(x.code, e.target.value)}
                        placeholder={t('rep.one_line')} />
                    : <Lines text={x.text} />}
                </div>
              )
            })}
          </section>

          {/* 2) الحوادث */}
          <section className="card cw-sec auto">
            <h3><span className="lat">2)</span> {t('rep.m2')}</h3>
            {a.incidents.map((g) => (
              <div key={g.code} className="cw-part">
                <h5>{g.area}</h5>
                <p className="cm-counts">
                  {t('rep.m_inc')} (<b className="lat">{pad(g.incidents)}</b>) · {t('rep.m_leak')} (<b className="lat">{pad(g.leaks)}</b>) · {t('rep.m_shut')} (<b className="lat">{pad(g.shutdown)}</b>)
                </p>
                {g.items.length > 0 && (
                  <ul className="cw-lines">{g.items.map((x) => (
                    <li key={x.reference_no}>{t('rep.on')} <span className="lat">{fmt(x.date)}</span>{x.time ? <> {t('rep.at')} <span className="lat">{x.time}</span></> : ''} — <b>{x.title}</b>{x.description ? `: ${x.description}` : ''}</li>
                  ))}</ul>
                )}
              </div>
            ))}
          </section>

          {/* 3) تصاريح العمل */}
          <section className="card cw-sec auto">
            <h3><span className="lat">3)</span> {t('rep.m3')}</h3>
            <AreaTable rows={a.figures} cols={[['permits', t('rep.permits')]]} totals={a.totals} />
          </section>

          {/* 4) الاجتماعات والتدريب */}
          <section className="card cw-sec auto">
            <h3><span className="lat">4)</span> {t('rep.m4')}</h3>
            <AreaTable rows={a.figures} cols={[['meetings', t('rep.meetings')], ['training', t('rep.training')]]} totals={a.totals} />
          </section>
        </div>
      )}

      {(edit || data.mine) && data.stage !== 'Closed' && (
        <div className="ca-bar cw-bar">
          {edit ? (
            <>
              <button className="ca-btn ca-main" disabled={busy} onClick={() => act('submit')}>{t('hq.cw.submit')}</button>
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

      {ask && createPortal(
        <ReasonBox kind={ask} stage={data.stage} busy={busy} error={error}
          onClose={() => { setAsk(null); setError('') }}
          onSend={(text) => (ask === 'late' ? act('submit', { late_reason: text }) : act('return', { reason: text }))} />,
        document.body,
      )}
    </div>
  )
}

function Lines({ text }) {
  const { t } = useTranslation()
  const lines = String(text || '').split('\n').map((l) => l.trim()).filter(Boolean)
  if (lines.length === 0) return <p className="cw-nil">{t('rep.nil')}</p>
  return <ul className="cw-lines">{lines.map((l, i) => <li key={i}>{l}</li>)}</ul>
}

function AreaTable({ rows, cols, totals }) {
  const { t } = useTranslation()
  return (
    <table className="cw-t">
      <thead><tr><th>{t('rep.location')}</th>{cols.map(([k, l]) => <th key={k}>{l}</th>)}</tr></thead>
      <tbody>
        {rows.map((r) => (
          <tr key={r.code}>
            <td>{r.area}</td>
            {cols.map(([k]) => <td key={k} className="lat">{r.included ? (k === 'training' ? r[k] : pad(r[k])) : '—'}</td>)}
          </tr>
        ))}
        <tr><td><b>{t('rep.total')}</b></td>{cols.map(([k]) => <td key={k} className="lat"><b>{totals[k]}</b></td>)}</tr>
      </tbody>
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
          <p className="ov-muted">{kind === 'late' ? t('hq.cm.late_hint') : t(`hq.cw.return_to.${stage}`)}</p>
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