import { useState } from 'react'
import { createPortal } from 'react-dom'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../context/AuthContext'
import api from '../../services/api'

// أزرار صفحة البلاغ في الإدارة: الاستلام (UC-48)، والإحالة (UC-10)،
// والاعتماد النهائي (UC-11)، والإرجاع بسبب (UC-12)

// مرحلة كل دور: الأزرار تظهر فقط لصاحب المرحلة الحالية
const MY_STAGE = {
  HQReportsSpecialist: 'HQReview',
  HQCoordinator: 'HQConfirm',
  Monitor: 'MonitorApproval',
  DepartmentManager: 'ManagerApproval',
}

export default function CaseActions({ c, onClaimed }) {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [noActions, setNoActions] = useState(false)
  const [returning, setReturning] = useState(false)

  if (!user || MY_STAGE[user.role] !== c.stage) return null   // مش مرحلتي ← بلا أزرار

  const isSpecialist = user.role === 'HQReportsSpecialist'
  const claimedByMe = c.claimed_by?.id === user.id
  const claimedByOther = c.claimed_by && !claimedByMe
  const isManager = user.role === 'DepartmentManager'
  const needsNoActions = user.role === 'HQCoordinator' && c.actions.length === 0   // UC-10 مسار 3أ

  // ينادي الرابط، ولو نجح: الاستلام يحدّث الصفحة، والباقي يرجع للوارد
  const run = async (action, body = {}) => {
    setBusy(true)
    setError('')
    try {
      await api.post(`/hq/cases/${c.id}/${action}`, body)
      if (action === 'claim') onClaimed()
      else navigate('/inbox')
    } catch (e) {
      setError(e.response?.data?.message || t('hq.load_error'))
    } finally {
      setBusy(false)
    }
  }

  // 2أ: استلمه أخصائي آخر ← رسالة بلا أزرار
  if (isSpecialist && claimedByOther) {
    return <div className="ca-bar"><span className="ca-note">{t('hq.act.claimed_other', { name: c.claimed_by.name })}</span></div>
  }

  return (
    <div className="ca-bar">
      {isSpecialist && !c.claimed_by ? (
        <button className="ca-btn ca-main" disabled={busy} onClick={() => run('claim')}>{t('hq.act.claim')}</button>
      ) : (
        <>
          {needsNoActions && (
            <label className="ca-check">
              <input type="checkbox" checked={noActions} onChange={(e) => setNoActions(e.target.checked)} />
              {t('hq.act.no_actions')}
            </label>
          )}
          <button
            className="ca-btn ca-main"
            disabled={busy || (needsNoActions && !noActions)}
            onClick={() => (isManager ? run('approve') : run('forward', needsNoActions ? { no_actions: true } : {}))}
          >
            {isManager ? t('hq.act.approve') : t('hq.act.forward')}
          </button>
          <button className="ca-btn ca-back" disabled={busy} onClick={() => setReturning(true)}>{t('hq.act.return')}</button>
        </>
      )}
      {error && <span className="ca-error">{error}</span>}

      {returning && (
        <ReturnModal
          stage={c.stage}
          busy={busy}
          error={error}
          onClose={() => { setReturning(false); setError('') }}
          onSend={(reason) => run('return', { reason })}
        />
      )}
    </div>
  )
}

// نافذة سبب الإرجاع — السبب إلزامي (UC-12 مسار 3أ)
function ReturnModal({ stage, busy, error, onClose, onSend }) {
  const { t } = useTranslation()
  const [reason, setReason] = useState('')
  const ok = reason.trim() !== ''

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ca-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3>{t('hq.act.return_title')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ca-body">
          <p className="ov-muted">{t(`hq.act.return_to.${stage}`)}</p>
          <textarea
            className="ca-text"
            rows={4}
            maxLength={2000}
            autoFocus
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            placeholder={t('hq.act.reason_ph')}
          />
          {error && <div className="ca-error">{error}</div>}
          <div className="ca-row">
            <button className="ca-btn ca-back" disabled={busy || !ok} onClick={() => onSend(reason.trim())}>{t('hq.act.return_send')}</button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>,
    document.body,
  )
}