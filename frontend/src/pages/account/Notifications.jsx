import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../../context/AuthContext'
import api from '../../services/api'
import { CATEGORIES, notifLink } from '../../components/notifLink'
import '../Dashboard.css'
import '../hq/Overview.css'
import '../hq/CasePage.css'
import '../../components/NotificationBell.css'
import './Account.css'

// UC-28: شاشة الإشعارات — نفس فكرة الهاتف: «غير مُنجزة» و«مُنجزة»
// FR-82: مصنّفة عاجل / مُرجَع / جديد · FR-83: الضغط يفتح العنصر · FR-85: فتح الشاشة يصفّر غير المقروء

const when = (s) => {
  if (!s) return ''
  const d = new Date(String(s).replace(' ', 'T'))
  if (Number.isNaN(d.getTime())) return String(s).slice(0, 16)
  const p = (n) => String(n).padStart(2, '0')
  return `${p(d.getDate())}/${p(d.getMonth() + 1)}/${d.getFullYear()} ${p(d.getHours())}:${p(d.getMinutes())}`
}

export default function Notifications() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [tab, setTab] = useState('pending')
  const [cat, setCat] = useState('')
  const [list, setList] = useState(null)         // null = يحمّل، false = خطأ
  const [counts, setCounts] = useState({ pending: 0, done: 0 })
  const [next, setNext] = useState(null)
  const [more, setMore] = useState(false)

  // أول فتح: نعلّموا الكل مقروء (FR-85)، وبعدها نجيبوا القائمة بحالتها الجديدة
  useEffect(() => {
    api.post('/notifications/read-all')
      .catch(() => {})
      .then(() => api.get('/notifications'))
      .then((r) => {
        setList(r.data.items); setNext(r.data.next_page)
        setCounts({ pending: r.data.pending, done: r.data.done })
      })
      .catch(() => setList(false))
  }, [])

  const loadMore = () => {
    setMore(true)
    api.get('/notifications', { params: { page: next } })
      .then((r) => { setList((l) => [...l, ...r.data.items]); setNext(r.data.next_page) })
      .catch(() => {})
      .finally(() => setMore(false))
  }

  // «غير مُنجزة» = يحتاج تصرفك (ما تمش)، «مُنجزة» = تم
  const items = (list || [])
    .filter((n) => (tab === 'done' ? n.is_done : !n.is_done))
    .filter((n) => !cat || n.category === cat)

  const open = (n) => {
    const to = notifLink(n, user?.role)
    if (to) navigate(to)
  }

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div><h1 className="dash-hi">{t('notif.title')}</h1></div>
      </div>

      <div className="cp-tabs" role="tablist">
        {['pending', 'done'].map((x) => (
          <button key={x} role="tab" aria-selected={tab === x} className={tab === x ? 'on' : ''} onClick={() => setTab(x)}>
            {t(`notif.tab_${x}`)} <span className="lat ac-tabn">{counts[x]}</span>
          </button>
        ))}
      </div>

      <div className="ac-chips">
        <button className={`ac-chip ${cat === '' ? 'on' : ''}`} onClick={() => setCat('')}>{t('notif.all')}</button>
        {CATEGORIES.map((c) => (
          <button key={c} className={`ac-chip ${cat === c ? 'on' : ''}`} onClick={() => setCat(cat === c ? '' : c)}>
            {t(`notif.cat.${c}`)}
          </button>
        ))}
      </div>

      {list === false && <div className="ov-error">{t('hq.load_error')}</div>}
      {list === null && <p className="dash-sub">{t('hq.loading')}</p>}

      {list && (
        <section className="card ac-list">
          {items.length === 0 && <div className="ov-empty ac-empty">{t(tab === 'done' ? 'notif.empty_done' : 'notif.empty_pending')}</div>}
          {items.map((n) => {
            const to = notifLink(n, user?.role)
            return (
              <button key={n.id} className={`ac-row ${to ? 'go' : ''}`} onClick={() => open(n)} disabled={!to}>
                <span className={`nb-cat nb-${n.category}`}>{t(`notif.cat.${n.category}`, n.category)}</span>
                <span className="ac-main">
                  <span className="ac-text">{n.text}</span>
                  <span className="ac-meta">
                    {n.reference_no && <b className="lat">{n.reference_no}</b>}
                    <span className="lat">{when(n.created_at)}</span>
                    {n.needs_action && !n.is_done && <span className="ac-need">{t('notif.needs_action')}</span>}
                  </span>
                </span>
                {to && <span className="ac-go">{t('notif.open')}</span>}
              </button>
            )
          })}
          {next && (
            <div className="ac-more">
              <button className="ca-btn" onClick={loadMore} disabled={more}>{t('notif.more')}</button>
            </div>
          )}
        </section>
      )}
    </div>
  )
}