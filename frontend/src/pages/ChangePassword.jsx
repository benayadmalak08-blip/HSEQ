import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { changePassword } from '../services/auth'
import LanguageToggle from '../components/LanguageToggle'
import logoDark from '../assets/logo_t.png'
import './ChangePassword.css'

const LockIcon = () => (
  <svg viewBox="0 0 24 24" className="ic">
    <rect x="5" y="11" width="14" height="9" rx="2" /><path d="M8 11V8a4 4 0 0 1 8 0v3" />
  </svg>
)
const EyeIcon = ({ off }) => (
  <svg viewBox="0 0 24 24" className="ic">
    <path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z" /><circle cx="12" cy="12" r="3" />
    {off && <path d="M3 3l18 18" />}
  </svg>
)

export default function ChangePassword() {
  const { t } = useTranslation()
  const navigate = useNavigate()

  const [current, setCurrent] = useState('')
  const [pw, setPw] = useState('')
  const [confirm, setConfirm] = useState('')
  const [showPw, setShowPw] = useState(false)
  const [touched, setTouched] = useState({})
  const [loading, setLoading] = useState(false)
  const [serverError, setServerError] = useState('')

  const hasLen = pw.length >= 8
  const hasMix = /[A-Za-z\u0600-\u06FF]/.test(pw) && /\d/.test(pw)
  const policyOk = hasLen && hasMix
  const match = confirm.length > 0 && pw === confirm
  const valid = current.length > 0 && policyOk && match

  const onSubmit = async (e) => {
    e.preventDefault()
    setTouched({ current: true, pw: true, confirm: true })
    setServerError('')
    if (!valid) return
    setLoading(true)
    try {
      await changePassword(current, pw)
      navigate('/')
    } catch (err) {
      setServerError(err?.response?.data?.message || t('change.error'))
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="cp-stage">
      <div className="cp-lang"><LanguageToggle /></div>

      <div className="cp-split">
        <aside className="cp-brand">
          <img className="cp-brand-logo" src={logoDark} alt="HSEQ" />
          <span className="cp-gold-line" />
          <div className="cp-pillars">
            {['السلامة', 'الصحة', 'البيئة', 'الجودة'].map((p) => (
              <span className="cp-pillar" key={p}>
                <span className="cp-pdot" />
                {p}
              </span>
            ))}
          </div>
        </aside>

        <span className="cp-divider" />

        <div className="cp-form-side">
          <form className="cp-card" onSubmit={onSubmit} noValidate>
            <h1 className="cp-title">{t('change.title')}</h1>
            <p className="cp-sub">{t('change.subtitle')}</p>

            <label className="c-field">
              <span className="c-label">{t('change.current')}</span>
              <span className="c-input">
                <LockIcon />
                <input
                  type={showPw ? 'text' : 'password'}
                  value={current}
                  placeholder={t('change.current_ph')}
                  onChange={(e) => setCurrent(e.target.value)}
                  onBlur={() => setTouched((s) => ({ ...s, current: true }))}
                  autoComplete="current-password"
                />
              </span>
            </label>

            <label className="c-field">
              <span className="c-label">{t('change.new')}</span>
              <span className={`c-input ${touched.pw && pw && !policyOk ? 'err' : ''}`}>
                <LockIcon />
                <input
                  type={showPw ? 'text' : 'password'}
                  value={pw}
                  placeholder={t('change.new_ph')}
                  onChange={(e) => setPw(e.target.value)}
                  onBlur={() => setTouched((s) => ({ ...s, pw: true }))}
                  autoComplete="new-password"
                />
                <button type="button" className="eye" onClick={() => setShowPw((v) => !v)} aria-label="toggle">
                  <EyeIcon off={showPw} />
                </button>
              </span>
              {touched.pw && pw && !policyOk && (
                <span className="c-err">✕ {t('change.policy')}</span>
              )}
            </label>

            <label className="c-field">
              <span className="c-label">{t('change.confirm')}</span>
              <span className={`c-input ${touched.confirm && confirm && !match ? 'err' : ''}`}>
                <LockIcon />
                <input
                  type={showPw ? 'text' : 'password'}
                  value={confirm}
                  placeholder={t('change.confirm_ph')}
                  onChange={(e) => setConfirm(e.target.value)}
                  onBlur={() => setTouched((s) => ({ ...s, confirm: true }))}
                  autoComplete="new-password"
                />
              </span>
              {touched.confirm && confirm && !match && (
                <span className="c-err">✕ {t('change.mismatch')}</span>
              )}
            </label>

            {serverError && <div className="c-alert">{serverError}</div>}

            <button className="c-btn" type="submit" disabled={loading || !valid}>
              {loading ? t('change.submitting') : t('change.submit')}
            </button>

            <div className="cp-foot lat">HSEQ · MELLITAH · 2026</div>
          </form>
        </div>
      </div>
    </div>
  )
}