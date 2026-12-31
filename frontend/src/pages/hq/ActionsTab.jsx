import { useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../context/AuthContext'
import api from '../../services/api'

// تبويبة «الإجراءات» في صفحة البلاغ
// كل إجراء بحالته، ورسالة الأخصائي وصورة الإثبات (FR-43)، وسبب الإرجاع وتاريخ الإغلاق
// UC-15 / FR-44: مدير الإدارة يغلق الإجراء المؤكد أو يرجعه للأخصائي بسبب

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')

// عنوان الصورة: نفس خادم الـ API بدون /api
const storageUrl = (p) => {
  if (!p || p.startsWith('http')) return p
  const base = (api.defaults.baseURL || '').replace(/\/api\/?$/, '')
  return `${base}/storage/${p}`
}

export default function ActionsTab({ actions, caseStage, onChanged }) {
  const { t } = useTranslation()
  const { user } = useAuth()
  const today = new Date().toISOString().slice(0, 10)
  const [busy, setBusy] = useState(null)        // رقم الإجراء اللي يتنفذ عليه طلب
  const [error, setError] = useState({ id: null, msg: '' })
  const [returning, setReturning] = useState(null)   // الإجراء اللي نافذة إرجاعه مفتوحة

  if (actions.length === 0) return <section className="card"><div className="ov-empty">{t('hq.no_actions')}</div></section>

  // الأزرار لمدير الإدارة، على الإجراء المؤكد، والبلاغ قيد التنفيذ
  const canDecide = (a) => user?.role === 'DepartmentManager' && caseStage === 'InExecution' && a.closure_stage === 'AwaitingManagerClose'

  const run = async (a, action, body = {}) => {
    setBusy(a.id)
    setError({ id: null, msg: '' })
    try {
      await api.post(`/hq/actions/${a.id}/${action}`, body)
      setReturning(null)
      onChanged()
    } catch (e) {
      setError({ id: a.id, msg: e.response?.data?.message || t('hq.load_error') })
    } finally {
      setBusy(null)
    }
  }

  return (
    <div className="at-list">
      {actions.map((a) => {
        const late = ['NotSubmitted', 'ReturnedToSpecialist'].includes(a.closure_stage) && a.due_date < today
        return (
          <section key={a.id} className={`card at-card ${canDecide(a) ? 'at-wait' : ''}`}>
            <div className="at-head">
              <span className="ov-wk">{t(`hq.action_type.${a.type}`)}</span>
              <span className={`ov-wk cp-ac-${a.closure_stage}`}>{t(`hq.closure.${a.closure_stage}`)}</span>
              {late && <span className="ov-late">{t('hq.late')}</span>}
            </div>

            <p className="at-desc">{a.description}</p>
            <dl className="at-meta">
              <div><dt>{t('hq.col.department')}</dt><dd>{a.department}</dd></div>
              <div><dt>{t('hq.col.due')}</dt><dd className="lat">{fmt(a.due_date)}</dd></div>
              {a.closed_at && <div><dt>{t('hq.act_tab.closed_at')}</dt><dd className="lat">{fmt(a.closed_at)}</dd></div>}
            </dl>

            {/* FR-43: رسالة الأخصائي وصورة الإثبات */}
            {(a.manager_message || a.proof_photo_path) && (
              <div className="at-proof">
                <div className="at-proof-txt">
                  <b>{t('hq.act_tab.specialist_msg')}</b>
                  <p>{a.manager_message || '—'}</p>
                  {a.late_reason && <p className="ov-muted">{t('hq.act_tab.late_reason')}: {a.late_reason}</p>}
                </div>
                {a.proof_photo_path && (
                  <a href={storageUrl(a.proof_photo_path)} target="_blank" rel="noreferrer" className="at-photo">
                    <img src={storageUrl(a.proof_photo_path)} alt={t('hq.act_tab.proof')} loading="lazy" />
                  </a>
                )}
              </div>
            )}

            {/* سبب آخر إرجاع */}
            {a.return_reason && a.closure_stage !== 'Closed' && (
              <div className="cp-returned at-ret"><b>{t('hq.act_tab.returned_reason')}</b> — {a.return_reason}</div>
            )}

            {canDecide(a) && (
              <div className="ca-bar at-btns">
                <button className="ca-btn ca-main" disabled={busy === a.id} onClick={() => run(a, 'close')}>{t('hq.act_tab.close')}</button>
                <button className="ca-btn ca-back" disabled={busy === a.id} onClick={() => setReturning(a)}>{t('hq.act_tab.return')}</button>
                {error.id === a.id && !returning && <span className="ca-error">{error.msg}</span>}
              </div>
            )}
          </section>
        )
      })}

      {returning && (
        <ReturnActionModal
          busy={busy === returning.id}
          error={error.id === returning.id ? error.msg : ''}
          onClose={() => { setReturning(null); setError({ id: null, msg: '' }) }}
          onSend={(reason) => run(returning, 'return', { reason })}
        />
      )}
    </div>
  )
}

// نافذة سبب إرجاع الإجراء — السبب إلزامي (UC-15 3ب)
function ReturnActionModal({ busy, error, onClose, onSend }) {
  const { t } = useTranslation()
  const [reason, setReason] = useState('')
  const ok = reason.trim() !== ''

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ca-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3>{t('hq.act_tab.return_title')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ca-body">
          <p className="ov-muted">{t('hq.act_tab.return_hint')}</p>
          <textarea className="ca-text" rows={4} maxLength={2000} autoFocus value={reason}
            onChange={(e) => setReason(e.target.value)} placeholder={t('hq.act.reason_ph')} />
          {error && <div className="ca-error">{error}</div>}
          <div className="ca-row">
            <button className="ca-btn ca-back" disabled={busy || !ok} onClick={() => onSend(reason.trim())}>{t('hq.act_tab.return')}</button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>,
    document.body,
  )
}
