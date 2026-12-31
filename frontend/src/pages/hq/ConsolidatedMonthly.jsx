import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import { SitesBar } from './ConsolidatedWeekly'
import { monthLabel } from './monthLabel'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './Weekly.css'
import './Consolidated.css'

// UC-50 / FR-69: قائمة التقارير الشهرية المجمّعة (HSEQ-MR) · FR-70: «إنشاء» لأخصائي التقارير – الإدارة بعد نهاية الشهر

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

export default function ConsolidatedMonthly() {
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [data, setData] = useState(null)
  const [picking, setPicking] = useState(false)

  useEffect(() => {
    api.get('/hq/consolidated-monthly').then((r) => setData(r.data)).catch(() => setData(false))
  }, [])

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.cm.title')}</h1>
          <p className="dash-sub">{t('hq.cm.sub')}</p>
        </div>
        {data?.can_create && <button className="ca-btn ca-main" onClick={() => setPicking(true)}>{t('hq.cm.create')}</button>}
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}
      {data === null && <p className="dash-sub">{t('hq.loading')}</p>}

      {data && (
        <section className="card ib-card">
          {data.items.length === 0 ? <div className="ov-empty ib-empty">{t('hq.cm.empty')}</div> : (
            <div className="ov-table-wrap">
              <table className="ov-table">
                <thead><tr>
                  <th>{t('hq.cw.report')}</th><th>{t('hq.cm.month')}</th><th>{t('hq.cw.sites_in')}</th>
                  <th>{t('hq.col.status')}</th><th>{t('hq.cw.approved_at')}</th>
                </tr></thead>
                <tbody>
                  {data.items.map((r) => (
                    <tr key={r.id} className="ib-click" onClick={() => navigate(`/consolidated-monthly/${r.id}`)}>
                      <td className="lat"><b>{r.reference_no}</b></td>
                      <td>{monthLabel(r.month, i18n.language)}</td>
                      <td><SitesBar n={r.sites_in} total={r.sites_total} /></td>
                      <td>
                        <span className={`cw-stage cw-${r.stage}`}>{t(`hq.stage.${r.stage}`)}</span>
                        {r.returned && <span className="cw-flag ret">{t('hq.cw.returned')}</span>}
                        {r.is_late && <span className="cw-flag late">{t('hq.cw.late')}</span>}
                      </td>
                      <td className="lat">{r.approved_at ? fmt(r.approved_at) : '—'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}

      {picking && <CreateModal months={data.months} onClose={() => setPicking(false)}
        onDone={(id) => navigate(`/consolidated-monthly/${id}`)} />}
    </div>
  )
}

function CreateModal({ months, onClose, onDone }) {
  const { t, i18n } = useTranslation()
  const [month, setMonth] = useState(months[0]?.month || '')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const sel = months.find((m) => m.month === month)

  const create = async () => {
    setBusy(true); setError('')
    try {
      const r = await api.post('/hq/consolidated-monthly', { month })
      onDone(r.data.id)
    } catch (e) {
      setError(e.response?.data?.message || t('hq.load_error'))
      setBusy(false)
    }
  }

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ex-modal" onClick={(e) => e.stopPropagation()} role="dialog" aria-modal="true">
        <div className="ov-modal-h">
          <h3>{t('hq.cm.create')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ex-body">
          {months.length === 0 ? <p className="ov-muted">{t('hq.cm.no_months')}</p> : (
            <>
              <p className="ex-lbl">{t('hq.cm.pick_month')}</p>
              <div className="cw-weeks">
                {months.map((m) => (
                  <button key={m.month} className={`cw-week cm-month ${month === m.month ? 'on' : ''}`} onClick={() => setMonth(m.month)}>
                    <b>{monthLabel(m.month, i18n.language)}</b>
                    <SitesBar n={m.sites_in} total={m.sites_total} />
                  </button>
                ))}
              </div>
              {sel && sel.sites_in < sel.sites_total && (
                <p className="cw-warn">{t('hq.cw.partial_warn', { n: sel.sites_total - sel.sites_in })}</p>
              )}
            </>
          )}
          {error && <div className="ca-error">{error}</div>}
          <div className="ca-row">
            <button className="ca-btn ca-main" disabled={!month || busy} onClick={create}>{t('hq.cw.create_btn')}</button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>,
    document.body,
  )
}