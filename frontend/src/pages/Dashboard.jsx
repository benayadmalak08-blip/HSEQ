import { useEffect, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'
import api from '../services/api'
import refineryDay from '../assets/refinery_day_separate.png'  // صورة الحقل نهارًا (للوضع الفاتح)
import refineryNight from '../assets/refinery_night.jpg'       // صورة الحقل ليلًا (للوضع الداكن)
import logoFull from '../assets/logo_full_dark.png'            // الشعار الكامل مع العبارة
import './Dashboard.css'
import Overview from './hq/Overview'
import { HQ_ROLES } from '../components/nav'

// أيقونات التنبيهات
const ICONS = {
  warn: <><path d="M12 4l9 16H3z" /><path d="M12 10v4M12 17h.01" /></>,
  ok: <><circle cx="12" cy="12" r="9" /><path d="M8 12.5l3 3 5-6" /></>,
}
const Icon = ({ name }) => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{ICONS[name]}</svg>
)

// أيقونات البطاقات الأربع: مصمتة بتدرج ذهبي (ألوانها من CSS فتتبدل مع الثيم)
const TILE_ICONS = {
  // مجموعة أشخاص (المستخدمون)
  users: <><circle cx="12" cy="7.2" r="3.5" /><path d="M5.6 20.5c0-3.9 2.9-6.4 6.4-6.4s6.4 2.5 6.4 6.4z" /><circle cx="5" cy="9" r="2.5" /><path d="M.8 19.3c0-2.9 1.9-4.8 4.5-5-.9 1.4-1.4 3.1-1.4 5z" /><circle cx="19" cy="9" r="2.5" /><path d="M23.2 19.3c0-2.9-1.9-4.8-4.5-5 .9 1.4 1.4 3.1 1.4 5z" /></>,
  // ساعة (حسابات معطّلة)
  clock: <><circle cx="12" cy="12" r="9.2" fill="none" stroke="url(#tgold)" strokeWidth="2.2" /><path d="M12 6.8V12l3.6 2.3" fill="none" stroke="url(#tgold)" strokeWidth="2.2" strokeLinecap="round" /></>,
  // برج حفر (الحقول)
  rig: <g fill="none" stroke="url(#tgold)" strokeWidth="1.8" strokeLinejoin="round" strokeLinecap="round"><path d="M12 2.8L5.2 21.3M12 2.8l6.8 18.5M3 21.3h18M8.3 13h7.4M9.7 8.8h4.6M6.7 17.3h10.6M8.3 13l7.4 4.3M15.7 13l-7.4 4.3" /><circle cx="12" cy="2.8" r="1.3" fill="url(#tgold)" stroke="none" /></g>,
  // مبنى (الأقسام)
  grid: <><path d="M2.5 21V9l7-3.6V21z" /><path d="M10.8 21V3h10.7v18z" /><g className="hole"><rect x="13.2" y="6" width="2" height="2" rx=".4" /><rect x="17" y="6" width="2" height="2" rx=".4" /><rect x="13.2" y="10" width="2" height="2" rx=".4" /><rect x="17" y="10" width="2" height="2" rx=".4" /><rect x="13.2" y="14" width="2" height="2" rx=".4" /><rect x="17" y="14" width="2" height="2" rx=".4" /><rect x="4.8" y="11" width="2" height="2" rx=".4" /><rect x="4.8" y="15" width="2" height="2" rx=".4" /><rect x="15" y="18" width="2.4" height="3" /></g></>,
}
const TileIcon = ({ name }) => (
  <svg viewBox="0 0 24 24" fill="url(#tgold)" aria-hidden="true">
    <defs>
      <linearGradient id="tgold" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" style={{ stopColor: 'var(--tg1)' }} />
        <stop offset="100%" style={{ stopColor: 'var(--tg2)' }} />
      </linearGradient>
    </defs>
    {TILE_ICONS[name]}
  </svg>
)

// هل المستخدم مطفي الحركات من إعدادات جهازه؟
const calm = () => window.matchMedia?.('(prefers-reduced-motion: reduce)').matches

// ===== الرقم يعدّ من 0 لين قيمته =====
function CountUp({ value, ms = 900 }) {
  const [n, setN] = useState(0)
  const still = calm()   // الحركات مطفية ← يطلع الرقم مباشرة
  useEffect(() => {
    if (typeof value !== 'number' || still) return
    let raf
    const t0 = performance.now()
    const step = (now) => {
      const p = Math.min(1, (now - t0) / ms)
      setN(Math.round(value * (1 - Math.pow(1 - p, 3))))   // يبطّأ في الآخر
      if (p < 1) raf = requestAnimationFrame(step)
    }
    raf = requestAnimationFrame(step)
    return () => cancelAnimationFrame(raf)
  }, [value, ms, still])
  return typeof value === 'number' && !still ? n : value
}

// خط ناعم يمر بالنقاط (بدل الخطوط المكسّرة)
function smooth(pts) {
  if (pts.length < 2) return ''
  let d = `M${pts[0][0]},${pts[0][1]}`
  for (let i = 0; i < pts.length - 1; i++) {
    const [x0, y0] = pts[i - 1] || pts[i]
    const [x1, y1] = pts[i]
    const [x2, y2] = pts[i + 1]
    const [x3, y3] = pts[i + 2] || pts[i + 1]
    const c1x = x1 + (x2 - x0) / 6, c1y = y1 + (y2 - y0) / 6
    const c2x = x2 - (x3 - x1) / 6, c2y = y2 - (y3 - y1) / 6
    d += ` C${c1x},${c1y} ${c2x},${c2y} ${x2},${y2}`
  }
  return d
}

// ===== رسم نشاط النظام: منطقة متدرجة تنرسم، وخط لعمليات النظام =====
function ActivityChart({ days, t, lng }) {
  const [hover, setHover] = useState(null)
  const loc = lng?.startsWith('en') ? 'en-GB' : 'ar-LY'
  const rtl = !lng?.startsWith('en')
  const W = 600, H = 200, P = { t: 16, b: 28, x: 14 }
  const max = Math.max(1, ...days.map((d) => d.manual), ...days.map((d) => d.auto))
  const total = days.reduce((s, d) => s + d.manual + d.auto, 0)

  // في العربي الأيام تمشي من اليمين لليسار
  const xs = days.map((_, i) => {
    const k = rtl ? days.length - 1 - i : i
    return P.x + (k * (W - 2 * P.x)) / (days.length - 1)
  })
  const y = (v) => P.t + (1 - v / max) * (H - P.t - P.b)
  const manual = days.map((d, i) => [xs[i], y(d.manual)])
  const auto = days.map((d, i) => [xs[i], y(d.auto)])
  const ordered = (pts) => (rtl ? [...pts].reverse() : pts)
  const line = smooth(ordered(manual))
  const area = `${line} L${ordered(manual).at(-1)[0]},${H - P.b} L${ordered(manual)[0][0]},${H - P.b} Z`

  return (
    <div className="ch">
      <div className="ch-legend">
        <span><i className="sw manual" />{t('dash.manual')}</span>
        <span><i className="sw auto line" />{t('dash.auto')}</span>
        <b className="ch-total">{t('dash.week_total', { n: total })}</b>
      </div>
      <div className="ch-wrap" onMouseLeave={() => setHover(null)}>
        <svg viewBox={`0 0 ${W} ${H}`} className="ch-svg" preserveAspectRatio="none" role="img" aria-label={t('dash.activity')}>
          <defs>
            <linearGradient id="chFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="var(--bronze)" stopOpacity=".45" />
              <stop offset="100%" stopColor="var(--bronze)" stopOpacity="0" />
            </linearGradient>
          </defs>
          {/* خطوط الخلفية */}
          {[0, 0.5, 1].map((f) => (
            <line key={f} className="ch-gl" x1="0" x2={W} y1={P.t + f * (H - P.t - P.b)} y2={P.t + f * (H - P.t - P.b)} />
          ))}
          <path className="ch-area" d={area} fill="url(#chFill)" />
          <path className="ch-line manual" d={line} pathLength="1" />
          <path className="ch-line auto" d={smooth(ordered(auto))} pathLength="1" />
          {hover !== null && <line className="ch-cross" x1={xs[hover]} x2={xs[hover]} y1={P.t} y2={H - P.b} />}
          {days.map((d, i) => (
            <g key={d.day} className={`ch-pt ${hover === i ? 'on' : ''}`}>
              <circle cx={xs[i]} cy={y(d.manual)} r="4" className="dot manual" />
              {d.auto > 0 && <circle cx={xs[i]} cy={y(d.auto)} r="3.5" className="dot auto" />}
            </g>
          ))}
        </svg>
        {/* أماكن الماوس: كل يوم عنده شريط شفاف يطلّع التلميح */}
        <div className="ch-hits">
          {days.map((d, i) => {
            const date = new Date(d.day + 'T12:00:00')
            return (
              <div key={d.day} className="ch-hit" style={{ left: `calc(${(xs[i] / W) * 100}% - ${50 / days.length}%)`, width: `${100 / days.length}%` }}
                onMouseEnter={() => setHover(i)} tabIndex={0} onFocus={() => setHover(i)} onBlur={() => setHover(null)}>
                {hover === i && (
                  // التلميح ما يطلعش برا الرسم عند الأطراف
                  <div className={`ch-tip ${xs[i] < W * 0.25 ? 'at-left' : xs[i] > W * 0.75 ? 'at-right' : ''}`}>
                    <b>{date.toLocaleDateString(loc, { weekday: 'long', day: 'numeric', month: 'short' })}</b>
                    <span><i className="sw manual" />{t('dash.manual')}: {d.manual}</span>
                    <span><i className="sw auto" />{t('dash.auto')}: {d.auto}</span>
                  </div>
                )}
                <span className="ch-x">{date.toLocaleDateString(loc, { weekday: 'short' })} <small>{date.getDate()}</small></span>
              </div>
            )
          })}
        </div>
      </div>
    </div>
  )
}

// ===== حلقة جاهزية الحقل: أخصائي تقارير + منسق HSEQ =====
function SiteRing({ site, t, delay }) {
  const parts = (site.reporters > 0 ? 1 : 0) + (site.coordinators > 0 ? 1 : 0)
  const pct = parts * 50
  const level = pct === 100 ? 'full' : pct === 50 ? 'half' : 'none'
  const R = 30, C = 2 * Math.PI * R
  return (
    <div className={`ring ${level}`} style={{ animationDelay: `${delay}ms` }}>
      <svg viewBox="0 0 76 76" aria-hidden="true">
        <circle cx="38" cy="38" r={R} className="ring-bg" />
        <circle cx="38" cy="38" r={R} className="ring-fg" strokeDasharray={C}
          style={{ '--off': C * (1 - pct / 100), '--full': C, animationDelay: `${delay}ms` }} />
      </svg>
      <b className="ring-pct"><CountUp value={pct} />%</b>
      <div className="ring-meta">
        <strong>{site.code}</strong>
        <span className={site.reporters ? 'y' : 'n'}>{site.reporters ? '✓' : '✗'} {t('dash.reporter')}</span>
        <span className={site.coordinators ? 'y' : 'n'}>{site.coordinators ? '✓' : '✗'} {t('dash.coordinator')}</span>
      </div>
    </div>
  )
}

// ===== حلقة الأدوار: الحقول / الإدارة / مدير النظام =====
const GROUPS = [
  { key: 'site', roles: ['SiteReportsSpecialist', 'SiteHSEQCoordinator'] },
  { key: 'hq', roles: ['HQReportsSpecialist', 'HQCoordinator', 'Monitor', 'DepartmentManager', 'QualityCoordinator'] },
  { key: 'admin', roles: ['SystemAdmin'] },
]
function RoleDonut({ byRole, t }) {
  const count = (r) => byRole.find((x) => x.role === r)?.count || 0
  const groups = GROUPS.map((g) => ({ ...g, value: g.roles.reduce((s, r) => s + count(r), 0) }))
  const total = groups.reduce((s, g) => s + g.value, 0)
  const R = 54, C = 2 * Math.PI * R, GAP = total > 0 ? 3 : 0
  // بداية كل قطعة = مجموع أطوال القطع اللي قبلها
  const segs = groups.map((g, i) => {
    const len = total ? (g.value / total) * C : 0
    const start = groups.slice(0, i).reduce((sum, x) => sum + (total ? (x.value / total) * C : 0), 0)
    return { ...g, len, start }
  })
  return (
    <div className="donut">
      <div className="donut-fig">
        <svg viewBox="0 0 140 140" aria-hidden="true">
          <circle cx="70" cy="70" r={R} className="ring-bg" />
          {segs.map((g) => {
            const seg = Math.max(0, g.len - GAP)
            return g.value > 0 && (
              <circle key={g.key} cx="70" cy="70" r={R} className={`donut-seg g-${g.key}`}
                strokeDasharray={`${seg} ${C - seg}`} strokeDashoffset={-g.start} />
            )
          })}
        </svg>
        <div className="donut-mid"><b><CountUp value={total} /></b><span>{t('dash.active_accounts')}</span></div>
      </div>
      <ul className="donut-legend">
        {groups.map((g) => (
          <li key={g.key}>
            <div className="dl-head"><i className={`sw g-${g.key}`} />{t(`dash.group_${g.key}`)}<b>{g.value}</b></div>
            {g.roles.length > 1 && (
              <div className="dl-roles">
                {g.roles.map((r) => (
                  <span key={r} className={count(r) === 0 ? 'zero' : ''}>{t(`roles.${r}`)} <b>{count(r)}</b></span>
                ))}
              </div>
            )}
          </li>
        ))}
      </ul>
    </div>
  )
}

// ===== نص كل تنبيه من ملفات الترجمة =====
function alertText(a, t) {
  const role = a.role ? t(`roles.${a.role}`) : ''
  switch (a.type) {
    case 'site_missing': return t('dash.al_site_missing', { site: a.site, role })
    case 'role_missing': return t('dash.al_role_missing', { role })
    case 'idle_admin': return a.days == null ? t('dash.al_admin_never', { name: a.name }) : t('dash.al_admin_idle', { name: a.name, days: a.days })
    case 'never_logged': return t('dash.al_never', { n: a.count, names: a.names.join('، ') })
    default: return ''
  }
}

// البطاقة ترتفع شوية وتلمع مكان الماوس
function Glass({ className = '', children }) {
  const ref = useRef(null)
  const move = (e) => {
    const r = ref.current.getBoundingClientRect()
    ref.current.style.setProperty('--mx', `${e.clientX - r.left}px`)
    ref.current.style.setProperty('--my', `${e.clientY - r.top}px`)
  }
  return <section ref={ref} className={`card glass ${className}`} onMouseMove={move}>{children}</section>
}

export default function Dashboard() {
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const isAdmin = user?.role === 'SystemAdmin'
  const [s, setS] = useState(null) // null = جاري التحميل

  // طلب واحد يجيب كل أرقام اللوحة
  useEffect(() => {
    if (!isAdmin) return
    api.get('/admin/stats').then((r) => setS(r.data)).catch(() => setS(false))
  }, [isAdmin])

  // أدوار الإدارة الأربعة: النظرة العامة (UC-54)
  if (HQ_ROLES.includes(user?.role)) return <Overview />

  // الأدوار الثانية: ترحيب بس لين نبنو لوحاتهم
  if (!isAdmin) {
    return (
      <div className="dash">
        <h1 className="dash-hi">{t('dash.hello')}، {user?.name}</h1>
        <p className="dash-sub">{t('dashboard.wip')}</p>
      </div>
    )
  }

  const v = (n) => (s ? n : '—')
  const tiles = [
    { label: t('dash.users'), value: v(s?.tiles.users), sub: s ? `${s.tiles.active} ${t('dash.active')}` : '', icon: 'users' },
    { label: t('dash.disabled'), value: v(s?.tiles.disabled), icon: 'clock' },
    { label: t('dash.sites'), value: v(s?.tiles.sites), icon: 'rig' },
    { label: t('dash.departments'), value: v(s?.tiles.departments), icon: 'grid' },
  ]

  return (
    <div className="dash">
      {/* الواجهة الترحيبية: صورتين للحقل (ليل ونهار) + الشعار */}
      <section className="dash-hero">
        <img className="hero-art art-night" src={refineryNight} alt="" aria-hidden="true" />
        <img className="hero-art art-day" src={refineryDay} alt="" aria-hidden="true" />
        <div className="hero-text">
          <img className="hero-logo" src={logoFull} alt="HSEQ — Safer Today .. Stronger Tomorrow" />
          <h1 className="dash-hi">{t('dash.hero_title')}</h1>
          <p className="hero-tag">{t('dash.hero_tag')}</p>
        </div>
        <div className="hero-hi">
          <b>{t('dash.hello')}، {user?.name}</b>
          <span>{t('dash.overview')}</span>
        </div>
      </section>

      {/* البطاقات الأربع: إطار ذهبي، سوداء في الداكن وبيضاء في الفاتح */}
      <div className="dash-tiles">
        {tiles.map((tile) => (
          <div className="tile" key={tile.label}>
            <div className="tile-ic"><TileIcon name={tile.icon} /></div>
            <div className="tile-txt">
              <div className="tile-val"><CountUp value={tile.value} /></div>
              <div className="tile-lbl">{tile.label}</div>
              {tile.sub && <div className="tile-sub">{tile.sub}</div>}
            </div>
          </div>
        ))}
      </div>

      {s === false && <p className="dash-err">{t('dash.load_error')}</p>}

      {/* الصف الأول: نشاط النظام + يحتاج انتباهك */}
      <div className="dash-grid">
        <Glass>
          <header className="card-h">{t('dash.activity')}</header>
          {s ? <ActivityChart days={s.activity} t={t} lng={i18n.language} /> : <div className="sk-block" />}
        </Glass>

        <Glass>
          <header className="card-h">{t('dash.attention')} {s?.alerts.length > 0 && <span className="al-count">{s.alerts.length}</span>}</header>
          {!s ? <div className="sk-block" /> : s.alerts.length === 0 ? (
            <div className="all-ok"><Icon name="ok" />{t('dash.all_ok')}</div>
          ) : (
            <ul className="alerts">
              {s.alerts.map((a, i) => (
                <li key={i} className={a.type === 'never_logged' ? 'info' : ''} style={{ animationDelay: `${i * 60}ms` }}>
                  <Icon name="warn" /><span>{alertText(a, t)}</span>
                </li>
              ))}
            </ul>
          )}
        </Glass>
      </div>

      {/* الصف الثاني: الحسابات حسب الدور + جاهزية الحقول */}
      <div className="dash-grid rev">
        <Glass>
          <header className="card-h">{t('dash.by_role')}</header>
          {s ? <RoleDonut byRole={s.byRole} t={t} /> : <div className="sk-block" />}
        </Glass>
        <Glass>
          <header className="card-h">{t('dash.readiness')}<small className="card-note">{t('dash.readiness_note')}</small></header>
          {s ? (
            <div className="rings">
              {s.bySite.map((site, i) => <SiteRing key={site.code} site={site} t={t} delay={i * 90} />)}
            </div>
          ) : <div className="sk-block" />}
        </Glass>
      </div>
    </div>
  )
}