// قائمة التنقل لكل دور، والأيقونات، وأسماء الأدوار (حسب SRS)

export const ROLE_NAMES = {
  SiteReportsSpecialist: 'أخصائي التقارير – الموقع',
  SiteHSEQCoordinator: 'منسق HSEQ – الموقع',
  HQReportsSpecialist: 'أخصائي التقارير – الإدارة',
  HQCoordinator: 'منسق HSEQ – الإدارة',
  Monitor: 'المراقب',
  DepartmentManager: 'مدير الإدارة',
  QualityCoordinator: 'منسق الجودة',
  SystemAdmin: 'مدير النظام',
}

export const MENU = {
  SystemAdmin: [
    { to: '/', key: 'nav.dashboard', icon: 'home' },
    { to: '/admin/users', key: 'nav.users', icon: 'users' },
    
    { to: '/admin/lookups', key: 'nav.lookups', icon: 'layers' },
    { to: '/admin/audit-logs', key: 'nav.audit_logs', icon: 'log' },
  ],
  default: [{ to: '/', key: 'nav.dashboard', icon: 'home' }],
}

const PATHS = {
  home: <path d="M4 11l8-7 8 7M6 10v9h12v-9" />,
  users: <>
    <circle cx="9" cy="8" r="3" /><path d="M3.5 19c0-3 3-4.6 6-4.6" />
    <circle cx="16.5" cy="9.5" r="2.4" /><path d="M14 19c0-2.3 2.2-3.6 4.6-3.6" />
  </>,
  key: <><circle cx="8" cy="12" r="3.2" /><path d="M11.2 12H21M17.5 12v3M20.5 12v2.2" /></>,
  layers: <path d="M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5" />,
  log: <><rect x="4" y="4" width="16" height="16" rx="2.5" /><path d="M8 9h8M8 13h8M8 17h5" /></>,
  chevron: <path d="M6 9l6 6 6-6" />,
}

export function NavIcon({ name, className = 'nav-ic' }) {
  return (
    <svg className={className} viewBox="0 0 24 24" fill="none" stroke="currentColor"
      strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {PATHS[name]}
    </svg>
  )
}