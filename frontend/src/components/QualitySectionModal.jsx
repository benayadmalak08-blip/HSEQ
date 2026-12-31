import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import api from '../services/api'
import './QualitySection.css'

// UC-51: نافذة منسق الجودة لكتابة «أنشطة الجودة» (القسم 12) في التقرير الأسبوعي المجمّع
// تطلع وحدها لما يكون فيه تقرير مجمّع مفتوح والقسم فاضي، أو من الإشعار

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

export default function QualitySectionModal({ id, onClose }) {
  const { t } = useTranslation()
  const [rep, setRep] = useState(null)      // null = يحمّل، false = خطأ
  const [text, setText] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [done, setDone] = useState(false)

  useEffect(() => {
    api.get(`/quality/consolidated-weekly/${id || 'current'}`)
      .then((r) => { setRep(r.data.report || false); setText(r.data.report?.quality_activities || '') })
      .catch(() => setRep(false))
  }, [id])

  const save = async () => {
    setBusy(true); setError('')
    try {
      await api.put(`/quality/consolidated-weekly/${rep.id}`, { quality_activities: text })
      setDone(true)
      setTimeout(onClose, 1100)
    } catch (e) {
      setError(e.response?.data?.message || t('hq.load_error'))
    } finally {
      setBusy(false)
    }
  }

  const lines = text.split('\n').filter((l) => l.trim()).length

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal qs-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="qs-head">
          <span className="qs-ic" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
              <path d="M12 3l7 3v5c0 4.5-3 8-7 10-4-2-7-5.5-7-10V6z" /><path d="M9 12l2 2 4-4" />
            </svg>
          </span>
          <div className="qs-ttl">
            <h3>{t('hq.qs.title')}</h3>
            {rep && (
              <p>
                <b className="lat">{rep.reference_no}</b>
                <span className="lat" dir="ltr">W{String(rep.week).padStart(2, '0')} · {fmt(rep.from)} – {fmt(rep.to)}</span>
              </p>
            )}
          </div>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>

        {rep === null && <div className="qs-body"><p className="ov-muted">{t('hq.loading')}</p></div>}
        {rep === false && <div className="qs-body"><p className="ov-muted">{t('hq.qs.none')}</p></div>}

        {rep && (
          <div className="qs-body">
            <section className="qs-auto">
              <h4>{t('hq.cw.ncs')} <small>{t('hq.cw.auto')}</small></h4>
              {rep.nonconformities.length === 0 ? <p className="qs-nil">Nil</p> : (
                <ul>{rep.nonconformities.map((n) => (
                  <li key={n.reference_no}><b className="lat">{n.reference_no}</b> · {n.site} · {n.title}</li>
                ))}</ul>
              )}
            </section>

            <label className="qs-field">
              <span>{t('hq.qs.label')}</span>
              <textarea rows={7} dir="ltr" value={text} autoFocus disabled={!rep.can_edit}
                onChange={(e) => { setText(e.target.value); setDone(false) }}
                placeholder={'Following up Semiannual Lifting Inspection for MCX\nMeeting with BV about Tank A calibration'} />
              <small>{t('hq.qs.hint', { n: lines })}</small>
            </label>

            {!rep.can_edit && <p className="qs-lock">{t('hq.qs.closed')}</p>}
            {error && <div className="ca-error">{error}</div>}

            <div className="qs-foot">
              {rep.can_edit && (
                <button className="ca-btn ca-main" disabled={busy || done} onClick={save}>
                  {done ? t('hq.qs.saved') : t('hq.qs.save')}
                </button>
              )}
              <button className="ca-btn" onClick={onClose}>{rep.can_edit ? t('hq.qs.later') : t('common.close')}</button>
            </div>
          </div>
        )}
      </div>
    </div>,
    document.body,
  )
}