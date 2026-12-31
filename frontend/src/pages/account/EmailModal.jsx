import { useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import { useAuth } from '../../context/AuthContext'
import './Password.css'

// الإعدادات ← تغيير البريد الإلكتروني (الموظف بنفسه)
// الخطوة 1: البريد الجديد + كلمة المرور الحالية ← يوصل رمز للبريد الجديد
// الخطوة 2: الرمز ← يتغيّر البريد، ويوصل تنبيه للبريد القديم

const MailIcon = () => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <rect x="3.5" y="5.5" width="17" height="13" rx="2.5" /><path d="M4 7l8 6 8-6" />
  </svg>
)

export default function EmailModal({ onClose }) {
  const { t } = useTranslation()
  const { user, setUser } = useAuth()
  const [step, setStep] = useState(1)       // 1 البريد  ·  2 الرمز  ·  3 تم
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [code, setCode] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [info, setInfo] = useState('')

  const fail = (err) => setError(err?.response?.status === 429 ? t('settings.email_too_many')
    : err?.response?.data?.errors?.email?.[0] || err?.response?.data?.message || t('change.error'))

  const sendCode = async (e) => {
    e?.preventDefault()
    if (!email.trim() || !password) return
    setBusy(true); setError('')
    try {
      const r = await api.post('/me/email/request', { email: email.trim(), password })
      setInfo(r.data.message); setCode(''); setStep(2)
    } catch (err) { fail(err) } finally { setBusy(false) }
  }

  const confirm = async (e) => {
    e.preventDefault()
    if (code.length !== 6) return
    setBusy(true); setError('')
    try {
      const r = await api.post('/me/email/confirm', { code })
      setUser({ ...user, email: r.data.email })
      setStep(3)
      setTimeout(onClose, 1800)
    } catch (err) { fail(err) } finally { setBusy(false) }
  }

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <form className="ov-modal pw-modal" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}
        onSubmit={step === 1 ? sendCode : confirm} noValidate>
        <div className="pw-head">
          <span className="pw-ic"><MailIcon /></span>
          <div>
            <h3>{t('settings.email_title')}</h3>
            <p>{step === 2 ? info : t('settings.email_sub')}</p>
          </div>
          <button type="button" className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>

        {step === 3 ? (
          <div className="pw-body pw-done">
            <span className="pw-check">✓</span>
            <b>{t('settings.email_done')}</b>
          </div>
        ) : step === 1 ? (
          <div className="pw-body">
            <label className="pw-field">
              <span>{t('settings.email_current')}</span>
              <div className="pw-input"><input dir="ltr" value={user?.email || '—'} disabled /></div>
            </label>
            <label className="pw-field">
              <span>{t('settings.email_new')}</span>
              <div className="pw-input">
                <input type="email" dir="ltr" autoComplete="email" autoFocus value={email}
                  onChange={(e) => { setEmail(e.target.value); setError('') }} />
              </div>
            </label>
            <div className="pw-sep" />
            <label className="pw-field">
              <span>{t('change.current')}</span>
              <div className="pw-input">
                <input type="password" dir="ltr" autoComplete="current-password" value={password}
                  onChange={(e) => { setPassword(e.target.value); setError('') }} />
              </div>
            </label>
            <p className="pw-hint">{t('settings.email_hint')}</p>

            {error && <div className="ca-error">{error}</div>}
            <div className="pw-foot">
              <button className="ca-btn ca-main" disabled={!email.trim() || !password || busy}>{busy ? '…' : t('settings.email_send')}</button>
              <button type="button" className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
            </div>
          </div>
        ) : (
          <div className="pw-body">
            <label className="pw-field">
              <span>{t('settings.email_code')}</span>
              <div className="pw-input">
                <input dir="ltr" inputMode="numeric" autoComplete="one-time-code" maxLength={6} autoFocus value={code}
                  className="em-code" onChange={(e) => { setCode(e.target.value.replace(/\D/g, '')); setError('') }} />
              </div>
            </label>
            <p className="pw-hint">{t('settings.email_code_hint')}</p>

            {error && <div className="ca-error">{error}</div>}
            <div className="pw-foot">
              <button className="ca-btn ca-main" disabled={code.length !== 6 || busy}>{busy ? '…' : t('settings.email_confirm')}</button>
              <button type="button" className="ca-btn" disabled={busy} onClick={() => { setStep(1); setError('') }}>{t('settings.email_back')}</button>
            </div>
            <button type="button" className="em-resend" disabled={busy} onClick={sendCode}>{t('settings.email_resend')}</button>
          </div>
        )}
      </form>
    </div>,
    document.body,
  )
}