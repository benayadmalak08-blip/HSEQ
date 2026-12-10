import { useEffect, useRef, useState } from 'react'
import { NavLink, Outlet, useLocation } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'
import { MENU, ROLE_NAMES, NavIcon } from './nav'
import LanguageToggle from './LanguageToggle'
import ThemeToggle from './ThemeToggle'
import LogoutButton from './LogoutButton'
import logoDark from '../assets/logo_word_dark.png'    // الشعار + كلمة HSEQ (للوضع الداكن)
import logoLight from '../assets/logo_word_light.png'  // نفسه للوضع الفاتح
import './AppLayout.css'

export default function AppLayout() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const { pathname } = useLocation()
  const [menuOpen, setMenuOpen] = useState(false)
  const menuRef = useRef(null)

  const items = MENU[user?.role] || MENU.default
  const initial = user?.name?.trim()?.[0] || '؟'

  // إغلاق قائمة المستخدم عند الضغط خارجها
  useEffect(() => {
    const close = (e) => { if (menuRef.current && !menuRef.current.contains(e.target)) setMenuOpen(false) }
    document.addEventListener('mousedown', close)
    return () => document.removeEventListener('mousedown', close)
  }, [])
  useEffect(() => setMenuOpen(false), [pathname])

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
            </NavLink>
          ))}
        </nav>

        <div className="tb-tools">
          <LanguageToggle />
          <ThemeToggle />
          <div className="tb-user" ref={menuRef}>
            <button className="tb-chip" onClick={() => setMenuOpen((o) => !o)} aria-expanded={menuOpen}>
              <span className="tb-av">{initial}</span>
              <span className="tb-who">
                <b>{user?.name}</b>
                <small>{ROLE_NAMES[user?.role] || user?.role}</small>
              </span>
              <NavIcon name="chevron" className="tb-chev" />
            </button>
            {menuOpen && (
              <div className="tb-menu">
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
          </NavLink>
        ))}
      </aside>

      {/* المحتوى: يتغير المفتاح مع كل صفحة فتعيد حركة الدخول */}
      <main className="shell-main">
        <div className="page" key={pathname}>
          <Outlet />
        </div>
      </main>
    </div>
  )
}