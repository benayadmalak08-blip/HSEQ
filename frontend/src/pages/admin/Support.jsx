import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import './Users.css'
import './Support.css'

// طلبات المساعدة («هل تواجه مشكلة؟» من صفحة الدخول) — مدير النظام
// يشوف الطلب وبيانات الحساب، ويغيّر الحالة، ويرد؛ والرد يوصل لبريد الحساب المسجّل بس

const STATUSES = ['New', 'InProgress', 'Closed']

function fmt(s, lng) {
  if (!s) return '—'
  const d = new Date(String(s).replace(' ', 'T'))
  const loc = lng?.startsWith('en') ? 'en-GB' : 'ar-LY'
  return `${d.toLocaleDateString(loc, { day: '2-digit', month: '2-digit', year: 'numeric' })} · ${d.toLocaleTimeString(loc, { hour: '2-digit', minute: '2-digit' })}`
}

export default function Support() {
  const { t, i18n } = useTranslation()
  const [tab, setTab] = useState('New')
  const [data, setData] = useState(null)
  const [open, setOpen] = useState(null)     // الطلب المفتوح للرد: { id, reply, status }
  const [busy, setBusy] = useState(false)
  const [toast, setToast] = useState(null)

  const load = () => {
    api.get('/admin/support-requests', { params: { status: tab } })
      .then((r) => setData(r.data)).catch(() => setData({ requests: [], counts: {} }))
  }
  useEffect(load, [tab])

  const say = (text, bad = false) => {
    setToast({ text, bad })
    setTimeout(() => setToast(null), 3500)
  }

  const save = async () => {
    setBusy(true)
    try {
      const r = await api.patch(`/admin/support-requests/${open.id}`, { status: open.status, reply: open.reply.trim() || null })
      if (open.reply.trim()) say(r.data.mail_sent ? t('support.admin.replied') : t('support.admin.reply_nomail'), !r.data.mail_sent)
      else say(t('support.admin.saved'))
      setOpen(null)
      load()
    } catch (e) {
      say(e?.response?.data?.message || t('users.error'), true)
    } finally {
      setBusy(false)
    }
  }

  const c = data?.counts || {}

  return (
    <div className="us">
      <header className="us-head">
        <div>
          <h1>{t('support.admin.title')}</h1>
          <p>{t('support.admin.sub')}</p>
        </div>
      </header>

      <div className="sr-tabs" role="tablist">
        {STATUSES.map((s) => (
          <button key={s} role="tab" aria-selected={tab === s} className={tab === s ? 'on' : ''} onClick={() => { setTab(s); setOpen(null) }}>
            {t(`support.st.${s}`)} <b className="lat">{c[s] ?? 0}</b>
          </button>
        ))}
      </div>

      {!data && <p className="sr-muted">{t('archiving.loading')}</p>}
      {data?.requests.length === 0 && <div className="us-card sr-empty">{t('support.admin.none')}</div>}

      <div className="sr-list">
        {data?.requests.map((r) => (
          <article key={r.id} className={`sr-item st-${r.status}`}>
            <header className="sr-top">
              <span className="sr-ref lat">{r.reference_no}</span>
              <span className={`sr-cat c-${r.category}`}>{t(`support.cats.${r.category}`)}</span>
              <span className="sr-date lat">{fmt(r.created_at, i18n.language)}</span>
            </header>

            <div className="sr-who">
              <span className="mono">{r.employee_no}</span>
              {r.user_id ? (
                <>
                  <b>{r.name}</b>
                  <span className="sr-muted">{t(`roles.${r.role}`)}{r.site_code ? ` · ${r.site_code}` : ''}</span>
                  <span className={`pill ${Number(r.is_active) ? 'p-on' : 'p-off'}`}><span className="dot" />
                    {Number(r.is_active) ? t('users.on') : t('users.off')}
                  </span>
                  <span className="sr-muted lat">{r.email}</span>
                </>
              ) : (
                <span className="sr-unknown">{t('support.admin.unknown')}</span>
              )}
            </div>

            <p className="sr-text" dir="auto">{r.message}</p>

            {r.reply && (
              <div className="sr-reply">
                <small>{t('support.admin.your_reply')} · {r.replied_by} · <span className="lat">{fmt(r.replied_at, i18n.language)}</span></small>
                <p dir="auto">{r.reply}</p>
              </div>
            )}

            {open?.id === r.id ? (
              <div className="sr-form">
                <textarea className="sr-input" rows={3} maxLength={2000} value={open.reply} disabled={!r.user_id}
                  placeholder={r.user_id ? t('support.admin.reply_ph') : t('support.admin.no_email')}
                  onChange={(e) => setOpen((o) => ({ ...o, reply: e.target.value }))} />
                <div className="sr-row">
                  <select className="sr-input sr-sel" value={open.status} onChange={(e) => setOpen((o) => ({ ...o, status: e.target.value }))}>
                    {STATUSES.map((s) => <option key={s} value={s}>{t(`support.st.${s}`)}</option>)}
                  </select>
                  <button className="us-btn" onClick={() => setOpen(null)}>{t('common.cancel')}</button>
                  <button className="us-btn solid" disabled={busy} onClick={save}>
                    {busy ? '…' : open.reply.trim() ? t('support.admin.send_reply') : t('common.save')}
                  </button>
                </div>
              </div>
            ) : (
              <div className="sr-row">
                {r.user_id && <Link className="us-btn" to="/admin/users">{t('support.admin.to_users')}</Link>}
                <button className="us-btn solid" onClick={() => setOpen({ id: r.id, reply: '', status: r.status === 'New' ? 'Closed' : r.status })}>
                  {t('support.admin.handle')}
                </button>
              </div>
            )}
          </article>
        ))}
      </div>

      {toast && <div className={`us-toast ${toast.bad ? 'bad' : ''}`} role="status">{toast.text}</div>}
    </div>
  )
}