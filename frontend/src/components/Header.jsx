import { useLocation } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'
import LanguageToggle from './LanguageToggle'
import ThemeToggle from './ThemeToggle'
import './Header.css'

const TITLES = {
  '/': 'nav.dashboard',
  '/admin/users': 'nav.users',
  '/admin/reset-requests': 'nav.reset_requests',
  '/admin/lookups': 'nav.lookups',
  '/admin/audit-logs': 'nav.audit_logs',
}

export default function Header() {
  const { t } = useTranslation()
  const { pathname } = useLocation()
  const { user } = useAuth()
  const initial = user?.name?.trim()?.[0] || '؟'

  return (
    <header className="hdr">
      <h2 className="hdr-title">{t(TITLES[pathname] || 'nav.dashboard')}</h2>
      <div className="hdr-actions">
        <LanguageToggle />
        <ThemeToggle />
        <div className="hdr-user">
          <span className="hdr-avatar">{initial}</span>
          <span className="hdr-name">{user?.name}</span>
        </div>
      </div>
    </header>
  )
}