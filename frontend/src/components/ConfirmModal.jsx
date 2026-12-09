import './ConfirmModal.css'

export default function ConfirmModal({
  open, title, message,
  confirmText = 'تأكيد', cancelText = 'إلغاء',
  onConfirm, onCancel, danger = false,
}) {
  if (!open) return null
  return (
    <div className="cm-overlay" onClick={onCancel}>
      <div className="cm-card" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        {title && <h3 className="cm-title">{title}</h3>}
        {message && <p className="cm-msg">{message}</p>}
        <div className="cm-actions">
          <button className="cm-btn cm-cancel" onClick={onCancel}>{cancelText}</button>
          <button className={`cm-btn ${danger ? 'cm-danger' : 'cm-confirm'}`} onClick={onConfirm}>
            {confirmText}
          </button>
        </div>
      </div>
    </div>
  )
}