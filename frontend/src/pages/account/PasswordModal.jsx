import { useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import { changePassword } from '../../services/auth'
import './Password.css'

// الإعدادات ← تغيير كلمة المرور (SRS: «ويمكن تغييرها لاحقًا من الإعدادات بعد إدخال الحالية»)
// نفس سياسة أول دخول: 8 أحرف على الأقل، حروف إنجليزية وأرقام (FR-7)

const LockIcon = () => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <rect x="5" y="10.5" width="14" height="10" rx="2.5" /><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3" /><circle cx="12" cy="15.5" r="1.3" />
  </svg>
)

function Field({ label, value, onChange, auto, autoFocus }) {
  const { t } = useTranslation()
  const [show, setShow] = useState(false)
  return (
    <label className="pw-field">
      <span>{label}</span>
      <div className="pw-input">
        <input type={show ? 'text' : 'password'} dir="ltr" value={value} autoComplete={auto} autoFocus={autoFocus}
          onChange={(e) => onChange(e.target.value)} />
        <button type="button" className="pw-eye" onClick={() => setShow(!show)} aria-label={show ? t('settings.hide') : t('settings.show')}>
          {show ? (
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round"><path d="M3 3l18 18M10.6 10.6a2 2 0 0 0 2.8 2.8M9.4 5.4A9.6 9.6 0 0 1 12 5c5 0 8.5 4.5 9.5 7a12 12 0 0 1-2.6 3.7M6.2 6.6C4.3 8 3 10 2.5 12c1 2.5 4.5 7 9.5 7a9.4 9.4 0 0 0 4-.9" /></svg>
          ) : (
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round"><path d="M2.5 12C3.5 9.5 7 5 12 5s8.5 4.5 9.5 7c-1 2.5-4.5 7-9.5 7s-8.5-4.5-9.5-7z" /><circle cx="12" cy="12" r="2.6" /></svg>
          )}
        </button>
      </div>
    </label>
  )
}

export default function PasswordModal({ onClose }) {
  const { t } = useTranslation()
  const [current, setCurrent] = useState('')
  const [pw, setPw] = useState('')
  const [confirm, setConfirm] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [done, setDone] = useState(false)
  // الشروط تتفحص لما يرص «حفظ»، وأول شرط ناقص يطلع كرسالة واحدة (بدل قائمة الشروط)
  const filled = current && pw && confirm
  const problem = () => {
    if (pw.length < 8) return t('settings.err_len')
    if (!/[A-Za-z]/.test(pw) || !/\d/.test(pw)) return t('settings.err_mix')
    if (pw !== confirm) return t('settings.err_match')
    return ''
  }

  const submit = async (e) => {
    e.preventDefault()
    if (!filled) return
    const p = problem()
    if (p) { setError(p); return }
    setBusy(true); setError('')
    try {
      await changePassword(current, pw)
      setDone(true)
      setTimeout(onClose, 1500)
    } catch (err) {
      setError(err?.response?.data?.message || t('change.error'))
    } finally {
      setBusy(false)
    }
  }

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <form className="ov-modal pw-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()} onSubmit={submit} noValidate>
        <div className="pw-head">
          <span className="pw-ic"><LockIcon /></span>
          <div>
            <h3>{t('change.title')}</h3>
            <p>{t('settings.pw_sub')}</p>
          </div>
          <button type="button" className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>

        {done ? (
          <div className="pw-body pw-done">
            <span className="pw-check">✓</span>
            <b>{t('settings.changed')}</b>
          </div>
        ) : (
          <div className="pw-body">
                       <Field label={t('change.current')} value={current} onChange={(v) => { setCurrent(v); setError('') }} auto="current-password" autoFocus />
            <div className="pw-sep" />
            <Field label={t('change.new')} value={pw} onChange={(v) => { setPw(v); setError('') }} auto="new-password" />
            <Field label={t('change.confirm')} value={confirm} onChange={(v) => { setConfirm(v); setError('') }} auto="new-password" />
            <p className="pw-hint">{t('settings.pw_rules')}</p>
                    <Field label={t('change.new')} value={pw} onChange={setPw} auto="new-password" />
            <Field label={t('change.confirm')} value={confirm} onChange={setConfirm} auto="new-password" />

            <ul className="pw-rules">
              {rules.map((r) => <li key={r.key} className={r.ok ? 'ok' : ''}><i>{r.ok ? '✓' : ''}</i>{r.text}</li>)}
            </ul>

            {error && <div className="ca-error">{error}</div>}

            <div className="pw-foot">
              <button className="ca-btn ca-main" disabled={!filled || busy}>{busy ? t('change.submitting') : t('change.submit')}</button>
              <button type="button" className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
            </div>
          </div>
        )}
      </form>
    </div>,
    document.body,
  )
}