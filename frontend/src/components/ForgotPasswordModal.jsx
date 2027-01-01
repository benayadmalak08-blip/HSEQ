import { useState } from 'react'
import { forgotPassword, resetPassword } from '../services/auth'
import './ForgotPasswordModal.css'

// نسيت كلمة المرور على 3 خطوات:
// 1) الرقم الوظيفي ← النظام يبعت رمزًا من 6 أرقام للبريد
// 2) الرمز + كلمة المرور الجديدة
// 3) تم
export default function ForgotPasswordModal({ open, onClose }) {
  const [step, setStep] = useState(1)
  const [empno, setEmpno] = useState('')
  const [code, setCode] = useState('')
  const [pw, setPw] = useState('')
  const [pw2, setPw2] = useState('')
  const [show, setShow] = useState(false)   // عين إظهار كلمة المرور (بدل عين المتصفح)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [info, setInfo] = useState('')

  if (!open) return null

  const serverMsg = (e, fallback) =>
    e?.response?.status === 429
      ? 'محاولات كثيرة. انتظر دقيقة ثم حاول مرة أخرى.'
      : e?.response?.data?.message || fallback

  async function sendCode(e) {
    e?.preventDefault()
    if (!empno.trim()) return
    setLoading(true); setError('')
    try {
      const r = await forgotPassword(empno.trim())
      setInfo(r.message)
      setStep(2)
    } catch (err) {
      setError(serverMsg(err, 'تعذّر إرسال الرمز، حاول مرة أخرى.'))
    } finally {
      setLoading(false)
    }
  }

  async function submitNew(e) {
    e.preventDefault()
    setError('')
    if (!/^\d{6}$/.test(code)) return setError('الرمز 6 أرقام.')
    if (pw.length < 8 || !/[A-Za-z]/.test(pw) || !/\d/.test(pw))
      return setError('كلمة المرور 8 أحرف على الأقل، وفيها حروف وأرقام.')
    if (pw !== pw2) return setError('كلمتا المرور غير متطابقتين.')
    setLoading(true)
    try {
      await resetPassword(empno.trim(), code, pw)
      setStep(3)
    } catch (err) {
      setError(serverMsg(err, 'تعذّر تعيين كلمة المرور.'))
    } finally {
      setLoading(false)
    }
  }

  function close() {
    setStep(1); setEmpno(''); setCode(''); setPw(''); setPw2(''); setShow(false)
    setError(''); setInfo(''); onClose()
  }

  return (
    <div className="fp-overlay" onClick={close}>
      <div className="fp-card" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        {step === 1 && (
          <form onSubmit={sendCode}>
            <h3 className="fp-title">نسيت كلمة المرور</h3>
            <p className="fp-msg">اكتب رقمك الوظيفي، وسيصلك رمز على بريدك الإلكتروني.</p>
            <input className="fp-input" placeholder="الرقم الوظيفي" value={empno}
              onChange={(e) => setEmpno(e.target.value)} autoFocus inputMode="numeric" />
            {error && <p className="fp-error">{error}</p>}
            <div className="fp-actions">
              <button type="button" className="fp-btn fp-cancel" onClick={close}>إلغاء</button>
              <button type="submit" className="fp-btn fp-confirm" disabled={loading}>{loading ? '...' : 'إرسال الرمز'}</button>
            </div>
          </form>
        )}

        {step === 2 && (
          <form onSubmit={submitNew}>
            <h3 className="fp-title">أدخل الرمز</h3>
            <p className="fp-msg">{info} الرمز صالح لمدة 15 دقيقة.</p>
            <input className="fp-input fp-code" placeholder="••••••" value={code} maxLength={6}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))} autoFocus inputMode="numeric" dir="ltr" />
            <div className="fp-pw">
              <input className="fp-input" type={show ? 'text' : 'password'} placeholder="كلمة المرور الجديدة" value={pw}
                onChange={(e) => setPw(e.target.value)} autoComplete="new-password" />
              <button type="button" className="fp-eye" onClick={() => setShow((v) => !v)}
                aria-label={show ? 'إخفاء كلمة المرور' : 'إظهار كلمة المرور'}>
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z" /><circle cx="12" cy="12" r="3" />
                  {show && <path d="M3 3l18 18" />}
                </svg>
              </button>
            </div>
            <div className="fp-pw">
              <input className="fp-input" type={show ? 'text' : 'password'} placeholder="تأكيد كلمة المرور" value={pw2}
                onChange={(e) => setPw2(e.target.value)} autoComplete="new-password" />
            </div>
            <p className="fp-hint">8 أحرف على الأقل، وفيها حروف وأرقام.</p>
            {error && <p className="fp-error">{error}</p>}
            <div className="fp-actions">
              <button type="button" className="fp-btn fp-cancel" onClick={() => sendCode()} disabled={loading}>إعادة إرسال الرمز</button>
              <button type="submit" className="fp-btn fp-confirm" disabled={loading}>{loading ? '...' : 'حفظ'}</button>
            </div>
          </form>
        )}

        {step === 3 && (
          <>
            <div className="fp-check">✓</div>
            <h3 className="fp-title">تم تعيين كلمة المرور</h3>
            <p className="fp-msg">ادخل الآن برقمك الوظيفي وكلمة المرور الجديدة.</p>
            <div className="fp-actions">
              <button className="fp-btn fp-confirm" onClick={close}>تسجيل الدخول</button>
            </div>
          </>
        )}
      </div>
    </div>
  )
}