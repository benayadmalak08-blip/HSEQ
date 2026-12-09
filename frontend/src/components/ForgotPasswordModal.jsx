import { useState } from 'react'
import { forgotPassword } from '../services/auth'
import './ForgotPasswordModal.css'

export default function ForgotPasswordModal({ open, onClose }) {
  const [empno, setEmpno] = useState('')
  const [loading, setLoading] = useState(false)
  const [done, setDone] = useState(false)
  const [error, setError] = useState('')

  if (!open) return null

  async function submit(e) {
    e.preventDefault()
    if (!empno.trim()) return
    setLoading(true); setError('')
    try {
      await forgotPassword(empno.trim())
      setDone(true)
    } catch {
      setError('تعذّر إرسال الطلب، حاول مرة أخرى.')
    } finally {
      setLoading(false)
    }
  }

  function close() {
    setEmpno(''); setDone(false); setError(''); onClose()
  }

  return (
    <div className="fp-overlay" onClick={close}>
      <div className="fp-card" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
        {done ? (
          <>
            <div className="fp-check">✓</div>
            <h3 className="fp-title">تم إرسال طلبك</h3>
            <p className="fp-msg">سيتواصل معك مدير النظام، ويصلك بريد بكلمة مرور جديدة.</p>
            <button className="fp-btn fp-confirm" onClick={close}>تمام</button>
          </>
        ) : (
          <form onSubmit={submit}>
            <h3 className="fp-title">نسيت كلمة المرور</h3>
            <p className="fp-msg">اكتب رقمك الوظيفي، وسيصل طلبك إلى مدير النظام.</p>
            <input
              className="fp-input"
              placeholder="الرقم الوظيفي"
              value={empno}
              onChange={(e) => setEmpno(e.target.value)}
              autoFocus
            />
            {error && <p className="fp-error">{error}</p>}
            <div className="fp-actions">
              <button type="button" className="fp-btn fp-cancel" onClick={close}>إلغاء</button>
              <button type="submit" className="fp-btn fp-confirm" disabled={loading}>
                {loading ? '...' : 'إرسال'}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  )
}