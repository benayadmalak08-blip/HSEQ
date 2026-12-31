import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../services/api'
import './SupportModal.css'

// «هل تواجه مشكلة؟» — طلب مساعدة لمدير النظام من صفحة الدخول (بدون تسجيل دخول)
// ما يطلبش كلمة المرور، والرد يوصل لبريد الموظف المسجّل في النظام
const CATS = ['inactive', 'email', 'login', 'other']

export default function SupportModal({ open, onClose, empno: initialNo = '', category: initialCat = '' }) {
  const { t, i18n } = useTranslation()
  const [empno, setEmpno] = useState(initialNo)
  const [cat, setCat] = useState(initialCat)
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [ref, setRef] = useState('')   // رقم الطلب بعد الإرسال

  if (!open) return null

  const close = () => {
    setEmpno(''); setCat(''); setMsg(''); setError(''); setRef('')
    onClose()
  }

  const send = async (e) => {
    e.preventDefault()
    if (!empno.trim() || !cat || msg.trim().length < 5) return setError(t('support.fill'))
    setBusy(true); setError('')
    try {
      const r = await api.post('/support-requests', { employee_no: empno.trim(), category: cat, message: msg.trim() })
      setRef(r.data.reference_no)
    } catch (err) {
      setError(err?.response?.status === 429 ? t('support.too_many') : (err?.response?.data?.message || t('support.failed')))
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="sp-overlay" onClick={close}>
      <div className="sp-card" role="dialog" aria-modal="true" dir={i18n.dir()} onClick={(e) => e.stopPropagation()}>
        {!ref ? (
          <form onSubmit={send}>
            <h3 className="sp-title">{t('support.title')}</h3>
            <p className="sp-msg">{t('support.sub')}</p>

            <label className="sp-lbl">{t('login.empno')}</label>
            <input className="sp-input lat" value={empno} onChange={(e) => setEmpno(e.target.value)}
              placeholder={t('login.empno_ph')} inputMode="numeric" autoFocus={!initialNo} />

            <label className="sp-lbl">{t('support.cat')}</label>
            <div className="sp-cats">
              {CATS.map((c) => (
                <button type="button" key={c} className={cat === c ? 'on' : ''} aria-pressed={cat === c} onClick={() => setCat(c)}>
                  {t(`support.cats.${c}`)}
                </button>
              ))}
            </div>

            <label className="sp-lbl">{t('support.message')}</label>
            <textarea className="sp-input sp-text" rows={4} maxLength={1000} value={msg}
              onChange={(e) => setMsg(e.target.value)} placeholder={t('support.message_ph')} autoFocus={!!initialNo} />

            <p className="sp-hint">🔒 {t('support.no_password')}</p>
            {error && <p className="sp-error">{error}</p>}

            <div className="sp-actions">
              <button type="button" className="sp-btn sp-cancel" onClick={close}>{t('common.cancel')}</button>
              <button type="submit" className="sp-btn sp-confirm" disabled={busy}>{busy ? '…' : t('support.send')}</button>
            </div>
          </form>
        ) : (
          <>
            <div className="sp-check">✓</div>
            <h3 className="sp-title">{t('support.done_title')}</h3>
            <p className="sp-msg">{t('support.done_msg')}</p>
            <p className="sp-ref lat">{ref}</p>
            <p className="sp-hint">{t('support.keep_ref')}</p>
            <div className="sp-actions">
              <button className="sp-btn sp-confirm" onClick={close}>{t('support.ok')}</button>
            </div>
          </>
        )}
      </div>
    </div>
  )
}