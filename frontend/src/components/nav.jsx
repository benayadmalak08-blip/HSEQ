/* eslint-disable react-refresh/only-export-components -- ملف ثوابت القائمة ومعاها أيقونتها */
// قائمة التنقل لكل دور، والأيقونات، وأسماء الأدوار (حسب SRS)

// الشاشات المشتركة لأدوار الإدارة الأربعة (SRS 3.1): تُزاد هنا شاشة شاشة
const HQ_MENU = [
  { to: '/', key: 'nav.overview', icon: 'home' },
  { to: '/inbox', key: 'nav.inbox', icon: 'inbox', badge: 'inbox' },
  { to: '/registry', key: 'nav.registry', icon: 'log' },
  { to: '/actions', key: 'nav.actions', icon: 'check' },
  { to: '/weekly', key: 'nav.weekly', icon: 'calendar' },
  { to: '/monthly', key: 'nav.monthly', icon: 'month' },
    { to: '/consolidated-weekly', key: 'nav.cweekly', icon: 'stack' },
      { to: '/consolidated-monthly', key: 'nav.cmonthly', icon: 'stackm' },
  { to: '/figures', key: 'nav.figures', icon: 'table' },
  { to: '/map', key: 'nav.map', icon: 'pin' },
  { to: '/stats', key: 'nav.stats', icon: 'chart' },
  { to: '/archive', key: 'nav.archive', icon: 'archive' },
]

// أخصائي التقارير – الإدارة: نفس القائمة + الاستيراد (UC-23، UC-24)
const HQ_SPECIALIST_MENU = [...HQ_MENU, { to: '/import', key: 'nav.import', icon: 'upload' }]
export const HQ_ROLES = ['HQReportsSpecialist', 'HQCoordinator', 'Monitor', 'DepartmentManager']
export const MENU = {
  SystemAdmin: [
    { to: '/', key: 'nav.dashboard', icon: 'home' },
    { to: '/admin/users', key: 'nav.users', icon: 'users' },
    
    { to: '/admin/lookups', key: 'nav.lookups', icon: 'layers' },
    { to: '/admin/audit-logs', key: 'nav.audit_logs', icon: 'log' },
     { to: '/admin/archiving', key: 'nav.archiving', icon: 'archive' },
     { to: '/admin/support', key: 'nav.support', icon: 'help' },
    ],
    HQReportsSpecialist: HQ_SPECIALIST_MENU,
  HQCoordinator: HQ_MENU,
  Monitor: HQ_MENU,
  DepartmentManager: HQ_MENU,
  default: [{ to: '/', key: 'nav.dashboard', icon: 'home' }],
}

const PATHS = {
  home: <path d="M4 11l8-7 8 7M6 10v9h12v-9" />,
   help: <><circle cx="12" cy="12" r="8.5" /><path d="M9.6 9.4a2.5 2.5 0 0 1 4.8.9c0 1.7-2.4 2.1-2.4 3.6M12 16.8v.1" /></>,
 users: <>
    <circle cx="9" cy="8" r="3" /><path d="M3.5 19c0-3 3-4.6 6-4.6" />
    <circle cx="16.5" cy="9.5" r="2.4" /><path d="M14 19c0-2.3 2.2-3.6 4.6-3.6" />
  </>,
  key: <><circle cx="8" cy="12" r="3.2" /><path d="M11.2 12H21M17.5 12v3M20.5 12v2.2" /></>,
  layers: <path d="M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5" />,
  log: <><rect x="4" y="4" width="16" height="16" rx="2.5" /><path d="M8 9h8M8 13h8M8 17h5" /></>,
  chevron: <path d="M6 9l6 6 6-6" />,
  calendar: <><rect x="4" y="5" width="16" height="15" rx="2.5" /><path d="M4 10h16M9 3v4M15 3v4" /></>,
  month: <><rect x="4" y="5" width="16" height="15" rx="2.5" /><path d="M4 10h16M9 3v4M15 3v4M8 14h3M13 14h3M8 17h3" /></>,
  table: <><rect x="4" y="4" width="16" height="16" rx="2.5" /><path d="M4 9.5h16M4 14.5h16M10 4v16" /></>,
  pin: <><path d="M12 21s-6.5-6-6.5-11a6.5 6.5 0 0 1 13 0c0 5-6.5 11-6.5 11z" /><circle cx="12" cy="10" r="2.3" /></>,
  chart: <><path d="M4 20h16" /><rect x="6" y="11" width="3" height="7" rx="1" /><rect x="11" y="6" width="3" height="12" rx="1" /><rect x="16" y="9" width="3" height="9" rx="1" /></>,
  archive: <><rect x="3.5" y="4" width="17" height="4.5" rx="1.5" /><path d="M5 8.5V18a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8.5M10 12.5h4" /></>,
    stack: <><path d="M12 3l9 4.5-9 4.5-9-4.5z" /><path d="M3 12l9 4.5 9-4.5M3 16.5l9 4.5 9-4.5" /></>,
      stackm: <><path d="M12 3l9 4.5-9 4.5-9-4.5z" /><path d="M3 12l9 4.5 9-4.5" /><path d="M8 17.5h8" /></>,
        upload: <><path d="M12 15V4M7.5 8.5L12 4l4.5 4.5" /><path d="M4 14.5V18a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-3.5" /></>,
  check: <><rect x="4" y="4" width="16" height="16" rx="2.5" /><path d="M8.5 12.5l2.5 2.5 4.5-5.5" /></>,
  inbox: <><path d="M4 13l2.5-7.5h11L20 13v5.5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18.5z" /><path d="M4 13h4.5l1.5 2.5h4l1.5-2.5H20" /></>,
}

export function NavIcon({ name, className = 'nav-ic' }) {
  return (
    <svg className={className} viewBox="0 0 24 24" fill="none" stroke="currentColor"
      strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {PATHS[name]}
    </svg>
  )
}