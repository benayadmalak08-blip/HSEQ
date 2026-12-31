import { useEffect, useRef, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'
import api from '../services/api'
import { notifLink } from './notifLink'
import './NotificationBell.css'

// زر الإشعارات في الشريط العلوي
// FR-85: عدد غير المقروء على الزر، ويتصفّر لما تتفتح شاشة الإشعارات
// FR-84: الإشعار الجديد يطلع في شريط فوق الشاشة، ويقعد لين المستخدم يضغط عليه (يفتح العنصر ويختفي)
// لو وصل إشعار ثاني والشريط مفتوح، الجديد ياخذ مكانه

const POLL_MS = 30000

export default function NotificationBell() {
  const { t } = useTranslation()
    const { user } = useAuth()
  const navigate = useNavigate()
  const { pathname } = useLocation()
  const [unread, setUnread] = useState(0)
  const [toast, setToast] = useState(null)
  const lastId = useRef(null)      // آخر إشعار شفناه، باش نعرفوا الجديد

  useEffect(() => {
    let alive = true
    const check = () => {
      api.get('/notifications').then((r) => {
        if (!alive) return
        setUnread(r.data.unread)
        const newest = r.data.items[0]
        // أول تحميل: نحفظوا آخر رقم بس، من غير شريط
        if (lastId.current !== null && newest && newest.id > lastId.current && !newest.is_read) {
          setToast(newest)
        }
        if (newest) lastId.current = Math.max(lastId.current ?? 0, newest.id)
        else if (lastId.current === null) lastId.current = 0
      }).catch(() => {})
    }
    check()
    const id = setInterval(check, POLL_MS)
    return () => { alive = false; clearInterval(id) }
  }, [pathname])

  const openToast = () => {
    const to = notifLink(toast, user?.role)
    setToast(null)
    api.post(`/notifications/${toast.id}/read`).then((r) => setUnread(r.data.unread)).catch(() => {})
    navigate(to || '/notifications')
  }

  const shownCount = pathname === '/notifications' ? 0 : unread

  return (
    <>
      <button className="hdr-btn nb-btn" onClick={() => navigate('/notifications')}
        aria-label={t('notif.title')} title={t('notif.title')}>
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
          <path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z" /><path d="M10 20.5a2 2 0 0 0 4 0" />
        </svg>
        {shownCount > 0 && <span className="nb-badge lat">{shownCount > 99 ? '99+' : shownCount}</span>}
      </button>

      {toast && (
        <div className="nb-toast" role="status">
          <button className="nb-toast-body" onClick={openToast}>
            <span className={`nb-cat nb-${toast.category}`}>{t(`notif.cat.${toast.category}`, toast.category)}</span>
            <span className="nb-toast-text">{toast.text}</span>
            <span className="nb-go">{t('notif.open')}</span>
          </button>
        </div>
      )}
    </>
  )
}