import { useEffect, useRef, useState } from 'react'
import { Link, NavLink, Outlet, useLocation } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'

import { MENU, NavIcon } from './nav'
import api from '../services/api'
import LanguageToggle from './LanguageToggle'
import ThemeToggle from './ThemeToggle'
import LogoutButton from './LogoutButton'
import NotificationBell from './NotificationBell'
import QualityPrompt from './QualityPrompt'
import logoDark from '../assets/logo_word_dark.png'    // الشعار + كلمة HSEQ (للوضع الداكن)
import logoLight from '../assets/logo_word_light.png'  // نفسه للوضع الفاتح
import './AppLayout.css'

export default function AppLayout() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const { pathname } = useLocation()
  // القائمة مفتوحة لصفحة معيّنة، فتتسكّر بروحها لما الصفحة تتبدل
  const [menuFor, setMenuFor] = useState(null)
  const menuOpen = menuFor === pathname
  const setMenuOpen = (v) => setMenuFor((cur) => {
    const open = typeof v === 'function' ? v(cur === pathname) : v
    return open ? pathname : null
  })
  const menuRef = useRef(null)

  const items = MENU[user?.role] || MENU.default
  const initial = user?.name?.trim()?.[0] || '؟'

  // إغلاق قائمة المستخدم عند الضغط خارجها
  useEffect(() => {
    const close = (e) => { if (menuRef.current && !menuRef.current.contains(e.target)) setMenuFor(null) }
    document.addEventListener('mousedown', close)
       return () => document.removeEventListener('mousedown', close)
  }, [])

  // عدد الوارد بجانب «الوارد» (أدوار الإدارة)، ويتحدّث مع كل تنقّل بين الصفحات
  const [inboxCount, setInboxCount] = useState(0)
  const hasInbox = items.some((it) => it.badge === 'inbox')
  useEffect(() => {
    if (!hasInbox) return
    api.get('/hq/inbox/count').then((r) => setInboxCount(r.data.count)).catch(() => {})
  }, [hasInbox, pathname])
  const badge = (it) => (it.badge === 'inbox' && inboxCount > 0 ? inboxCount : null)
  

  return (
    <div className="shell">
      {/* الشريط العلوي */}
      <header className="topbar">
        <div className="tb-brand">
          <img src={logoDark} alt="HSEQ" className="tb-logo logo-dark" />
          <img src={logoLight} alt="HSEQ" className="tb-logo logo-light" />
        </div>

        <nav className="tb-pills" aria-label={t('nav.menu', 'القائمة')}>
          {items.map((it) => (
            <NavLink key={it.to} to={it.to} end={it.to === '/'}
              className={({ isActive }) => `tb-pill ${isActive ? 'on' : ''}`}>
                           {t(it.key)}
              {badge(it) && <span className="tb-badge lat">{badge(it)}</span>}
            </NavLink>
          ))}
        </nav>

        <div className="tb-tools">
          <NotificationBell />
          <LanguageToggle />
          <ThemeToggle />
          <div className="tb-user" ref={menuRef}>
            <button className="tb-chip" onClick={() => setMenuOpen((o) => !o)} aria-expanded={menuOpen}>
              <span className="tb-av">{initial}</span>
              <span className="tb-who">
                <b>{user?.name}</b>
                <small>{user?.role ? t(`roles.${user.role}`) : ''}</small>
              </span>
              <NavIcon name="chevron" className="tb-chev" />
            </button>
            {menuOpen && (
              <div className="tb-menu">
                                <Link to="/settings" className="tb-menu-item">{t('settings.title')}</Link>
                <LogoutButton className="tb-menu-item danger" />
              </div>
            )}
          </div>
        </div>
      </header>

      {/* الشريط الجانبي الرفيع */}
      <aside className="rail" aria-label={t('nav.menu', 'القائمة')}>
        {items.map((it) => (
          <NavLink key={it.to} to={it.to} end={it.to === '/'} title={t(it.key)} aria-label={t(it.key)}
            className={({ isActive }) => `rail-btn ${isActive ? 'on' : ''}`}>
                      <NavIcon name={it.icon} />
            {badge(it) && <span className="rail-badge lat">{badge(it)}</span>}
          </NavLink>
        ))}
      </aside>

      {/* المحتوى: يتغير المفتاح مع كل صفحة فتعيد حركة الدخول */}
      <main className="shell-main">
        <div className="page" key={pathname}>
          <Outlet />
                    {user?.role === 'QualityCoordinator' && <QualityPrompt />}
        </div>
      </main>
    </div>
  )
}