
import { useState } from 'react'
import { createPortal } from 'react-dom'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../context/AuthContext'
import api from '../../services/api'

// أزرار مراجعة التقرير الأسبوعي أو الشهري في الإدارة (FR-52)
// الإحالة للمرحلة التالية، والاعتماد لمدير الإدارة، والإرجاع بسبب — لصاحب المرحلة فقط
// لا استلام في التقارير (UC-48 للبلاغ فقط)

const MY_STAGE = {
  HQReportsSpecialist: 'HQReview',
  HQCoordinator: 'HQConfirm',
  Monitor: 'MonitorApproval',
  DepartmentManager: 'ManagerApproval',
}

export default function ReportActions({ type, report, back }) {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [returning, setReturning] = useState(false)

  if (!user || MY_STAGE[user.role] !== report.stage) return null

  const isManager = user.role === 'DepartmentManager'

  const run = async (action, body = {}) => {
    setBusy(true)
    setError('')
    try {
      await api.post(`/hq/reports/${type}/${report.id}/${action}`, body)
      navigate(back)
    } catch (e) {
      setError(e.response?.data?.message || t('hq.load_error'))
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="ca-bar">
      <button className="ca-btn ca-main" disabled={busy} onClick={() => run(isManager ? 'approve' : 'forward')}>
        {isManager ? t('hq.act.approve') : t('hq.act.forward')}
      </button>
      <button className="ca-btn ca-back" disabled={busy} onClick={() => setReturning(true)}>{t('hq.act.return')}</button>
      {error && !returning && <span className="ca-error">{error}</span>}

      {returning && createPortal(
        <ReturnBox
          stage={report.stage}
          busy={busy}
          error={error}
          onClose={() => { setReturning(false); setError('') }}
          onSend={(reason) => run('return', { reason })}
        />,
        document.body,
      )}
    </div>
  )
}

function ReturnBox({ stage, busy, error, onClose, onSend }) {
  const { t } = useTranslation()
  const [reason, setReason] = useState('')
  const ok = reason.trim() !== ''

  return (
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ca-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3>{t('hq.wk.return_title')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>
        <div className="ca-body">
          <p className="ov-muted">{t(`hq.wk.return_to.${stage}`)}</p>
          <textarea className="ca-text" rows={4} maxLength={2000} autoFocus value={reason}
            onChange={(e) => setReason(e.target.value)} placeholder={t('hq.act.reason_ph')} />
          {error && <div className="ca-error">{error}</div>}
          <div className="ca-row">
            <button className="ca-btn ca-back" disabled={busy || !ok} onClick={() => onSend(reason.trim())}>{t('hq.act.return_send')}</button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>
  )
}
