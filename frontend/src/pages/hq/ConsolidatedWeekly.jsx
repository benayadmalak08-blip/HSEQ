import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './Weekly.css'
import './Consolidated.css'

// UC-50 / FR-69: قائمة التقارير الأسبوعية المجمّعة (الأسبوع، عدد الحقول الداخلة، الحالة، وقت الاعتماد)
// UC-38 / FR-70: «إنشاء تقرير أسبوعي مجمّع» لأخصائي التقارير – الإدارة، يختار أسبوعًا انتهى

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

export default function ConsolidatedWeekly() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [data, setData] = useState(null)
  const [picking, setPicking] = useState(false)

  useEffect(() => {
    api.get('/hq/consolidated-weekly').then((r) => setData(r.data)).catch(() => setData(false))
  }, [])

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.cw.title')}</h1>
          <p className="dash-sub">{t('hq.cw.sub')}</p>
        </div>
        {data?.can_create && (
          <button className="ca-btn ca-main" onClick={() => setPicking(true)}>{t('hq.cw.create')}</button>
        )}
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}
      {data === null && <p className="dash-sub">{t('hq.loading')}</p>}

      {data && (
        <section className="card ib-card">
          {data.items.length === 0 ? <div className="ov-empty ib-empty">{t('hq.cw.empty')}</div> : (
            <div className="ov-table-wrap">
              <table className="ov-table">
                <thead><tr>
                  <th>{t('hq.cw.report')}</th><th>{t('hq.wk.week')}</th><th>{t('hq.wk.period')}</th>
                  <th>{t('hq.cw.sites_in')}</th><th>{t('hq.col.status')}</th><th>{t('hq.cw.approved_at')}</th>
                </tr></thead>
                <tbody>
                  {data.items.map((r) => (
                    <tr key={r.id} className="ib-click" onClick={() => navigate(`/consolidated-weekly/${r.id}`)}>
                      <td className="lat"><b>{r.reference_no}</b></td>
                      <td className="lat">W{String(r.week).padStart(2, '0')}</td>
                      <td className="lat"><span dir="ltr">{fmt(r.from)} – {fmt(r.to)}</span></td>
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

      {picking && <CreateModal weeks={data.weeks} onClose={() => setPicking(false)}
        onDone={(id) => navigate(`/consolidated-weekly/${id}`)} />}
    </div>
  )
}

export function SitesBar({ n, total }) {
  return (
    <span className="cw-sites" title={`${n} / ${total}`}>
      <span className="cw-dots">{Array.from({ length: total }, (_, i) => <i key={i} className={i < n ? 'on' : ''} />)}</span>
      <b className="lat">{n}/{total}</b>
    </span>
  )
}

function CreateModal({ weeks, onClose, onDone }) {
  const { t } = useTranslation()
  const [from, setFrom] = useState(weeks[0]?.from || '')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const sel = weeks.find((w) => w.from === from)

  const create = async () => {
    setBusy(true); setError('')
    try {
      const r = await api.post('/hq/consolidated-weekly', { from })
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
          <h3>{t('hq.cw.create')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ex-body">
          {weeks.length === 0 ? <p className="ov-muted">{t('hq.cw.no_weeks')}</p> : (
            <>
              <p className="ex-lbl">{t('hq.cw.pick_week')}</p>
              <div className="cw-weeks">
                {weeks.map((w) => (
                  <button key={w.from} className={`cw-week ${from === w.from ? 'on' : ''}`} onClick={() => setFrom(w.from)}>
                    <b className="lat">W{String(w.week).padStart(2, '0')}</b>
                    <span className="lat" dir="ltr">{fmt(w.from)} – {fmt(w.to)}</span>
                    <SitesBar n={w.sites_in} total={w.sites_total} />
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
            <button className="ca-btn ca-main" disabled={!from || busy} onClick={create}>{t('hq.cw.create_btn')}</button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>,
    document.body,
  )
}