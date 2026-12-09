import { useState, useEffect } from 'react'
import { NavLink } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'
import LogoutButton from './LogoutButton'
import LanguageToggle from './LanguageToggle'
import ThemeToggle from './ThemeToggle'
import logo from '../assets/logo_t.png'
import './Sidebar.css'

const ROLE_AR = {
  SystemAdmin: 'مدير النظام',
  SiteReportsSpecialist: 'أخصائي تقارير موقع',
  SiteHSEQCoordinator: 'منسق HSEQ موقع',
  HQReportsSpecialist: 'أخصائي تقارير رئيسي',
  HQCoordinator: 'منسق رئيسي',
  Monitor: 'مراقب',
  DepartmentManager: 'مدير إدارة',
  QualityCoordinator: 'منسق الجودة',
}

const ICONS = {
  home: <path d="M4 11l8-7 8 7M6 10v9h12v-9" />,
  users: <>
    <circle cx="9" cy="8" r="3" />
    <path d="M3.5 19c0-3 3-4.6 6-4.6" />
    <circle cx="16.5" cy="9.5" r="2.4" />
    <path d="M14 19c0-2.3 2.2-3.6 4.6-3.6" />
  </>,
  key: <>
    <circle cx="8" cy="12" r="3.2" />
    <path d="M11.2 12H21M17.5 12v3M20.5 12v2.2" />
  </>,
  layers: <path d="M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5" />,
  log: <>
    <rect x="4" y="4" width="16" height="16" rx="2.5" />
    <path d="M8 9h8M8 13h8M8 17h5" />
  </>,
}

function Icon({ name }) {
  return (
    <svg className="sb-ic" viewBox="0 0 24 24" fill="none" stroke="currentColor"
      strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round">
      {ICONS[name]}
    </svg>
  )
}

const MENU = {
  SystemAdmin: [
    { to: '/', key: 'nav.dashboard', icon: 'home' },
    { to: '/admin/users', key: 'nav.users', icon: 'users' },
    { to: '/admin/reset-requests', key: 'nav.reset_requests', icon: 'key' },
    { to: '/admin/lookups', key: 'nav.lookups', icon: 'layers' },
    { to: '/admin/audit-logs', key: 'nav.audit_logs', icon: 'log' },
  ],
  default: [
    { to: '/', key: 'nav.dashboard', icon: 'home' },
  ],
}

function RigArt() {
  return (
    <svg className="sb-art" viewBox="0 0 258 120" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
      <defs>
        <linearGradient id="rigG" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#cf9d4e" stopOpacity="0" />
          <stop offset="1" stopColor="#cf9d4e" stopOpacity="0.5" />
        </linearGradient>
      </defs>
      <line x1="0" y1="96" x2="258" y2="96" stroke="url(#rigG)" strokeWidth="1" />
      <path d="M40 96 L54 36 L68 96 M45 76 H63 M48 58 H60 M51 44 H57" stroke="url(#rigG)" fill="none" strokeWidth="1.4" />
      <path d="M156 96 L165 52 L174 96 M159 78 H171 M162 64 H168" stroke="url(#rigG)" fill="none" strokeWidth="1.2" />
      <g stroke="url(#rigG)" fill="none" strokeWidth="1.4">
        <path d="M100 96 V72" /><path d="M83 66 L125 60" />
        <circle cx="104" cy="68" r="2.4" /><path d="M123 60 V74" />
      </g>
    </svg>
  )
}

export default function Sidebar() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [collapsed, setCollapsed] = useState(() => localStorage.getItem('sb_collapsed') === '1')

  useEffect(() => {
    localStorage.setItem('sb_collapsed', collapsed ? '1' : '0')
  }, [collapsed])

  const items = MENU[user?.role] || MENU.default
  const initial = user?.name?.trim()?.[0] || '؟'
  const roleLabel = ROLE_AR[user?.role] || user?.role || ''

  return (
    <aside className={`sb ${collapsed ? 'collapsed' : ''}`}>
      <div className="sb-top">
        <div className="sb-top-row">
          <div className="sb-brand">
            <img src={logo} alt="HSEQ" className="sb-logo" />
            <div className="sb-brand-txt">
              <span className="sb-sys">نظام HSEQ</span>
              <span className="sb-sub">مليتة للنفط والغاز</span>
            </div>
          </div>
          <button className="sb-collapse" onClick={() => setCollapsed((c) => !c)} aria-label="طي القائمة">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              <path d="M9 6l6 6-6 6" />
            </svg>
          </button>
        </div>
        <div className="sb-tools">
          <LanguageToggle />
          <ThemeToggle />
        </div>
      </div>

      <div className="sb-user-card">
        <div className="sb-avatar">{initial}</div>
        <div className="sb-user-meta">
          <span className="sb-name">{user?.name}</span>
          <span className="sb-badge">{roleLabel}</span>
        </div>
      </div>

      <span className="sb-menu-label">{t('nav.menu')}</span>
      <nav className="sb-nav">
        {items.map((it) => (
          <NavLink key={it.to} to={it.to} end={it.to === '/'}
            className={({ isActive }) => `sb-link ${isActive ? 'active' : ''}`}>
            <Icon name={it.icon} />
            <span className="sb-txt">{t(it.key)}</span>
            <span className="sb-chev">‹</span>
          </NavLink>
        ))}
      </nav>

      <RigArt />

      <div className="sb-foot">
        <LogoutButton className="sb-logout" />
      </div>
    </aside>
  )
}