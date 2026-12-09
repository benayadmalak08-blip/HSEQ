import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../context/AuthContext'
import api from '../services/api'
import './Dashboard.css'

const STAT = {
  users: <><circle cx="9" cy="8" r="3" /><path d="M3.5 19c0-3 3-4.6 6-4.6" /><circle cx="16.5" cy="9.5" r="2.4" /><path d="M14 19c0-2.3 2.2-3.6 4.6-3.6" /></>,
  key: <><circle cx="8" cy="12" r="3.2" /><path d="M11.2 12H21M17.5 12v3M20.5 12v2.2" /></>,
  layers: <path d="M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5" />,
  grid: <><rect x="4" y="4" width="7" height="7" rx="1.5" /><rect x="13" y="4" width="7" height="7" rx="1.5" /><rect x="4" y="13" width="7" height="7" rx="1.5" /><rect x="13" y="13" width="7" height="7" rx="1.5" /></>,
}
function StatIcon({ name }) {
  return (
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round">
      {STAT[name]}
    </svg>
  )
}

function fmt(s) {
  if (!s) return ''
  const d = new Date(s)
  return d.toLocaleDateString('ar-LY', { month: 'short', day: 'numeric' }) +
    ' · ' + d.toLocaleTimeString('ar-LY', { hour: '2-digit', minute: '2-digit' })
}

function useAdminStats(enabled) {
  const [data, setData] = useState(null)
  useEffect(() => {
    if (!enabled) return
    let on = true
    Promise.all([
      api.get('/admin/users').then((r) => r.data.users).catch(() => []),
      api.get('/admin/reset-requests').then((r) => r.data.requests).catch(() => []),
      api.get('/admin/sites').then((r) => r.data.sites).catch(() => []),
      api.get('/admin/departments').then((r) => r.data.departments).catch(() => []),
      api.get('/admin/audit-logs').then((r) => r.data.data || []).catch(() => []),
    ]).then(([users, resets, sites, depts, logs]) => {
      if (on) setData({ users, resets, sites, depts, logs })
    })
    return () => { on = false }
  }, [enabled])
  return data
}

export default function Dashboard() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const isAdmin = user?.role === 'SystemAdmin'
  const stats = useAdminStats(isAdmin)

  if (!isAdmin) {
    return (
      <div className="dash">
        <h1 className="dash-hi">{t('dash.hello')} {user?.name} 👋</h1>
        <p className="dash-sub">{t('dashboard.wip')}</p>
      </div>
    )
  }

  const activeCount = stats ? stats.users.filter((u) => u.is_active).length : '—'
  const tiles = [
    { label: t('dash.users'), value: stats?.users.length ?? '—', sub: stats ? `${activeCount} ${t('dash.active')}` : '', icon: 'users', grad: 'g1' },
    { label: t('dash.pending_resets'), value: stats?.resets.length ?? '—', icon: 'key', grad: 'g2' },
    { label: t('dash.sites'), value: stats?.sites.length ?? '—', icon: 'layers', grad: 'g3' },
    { label: t('dash.departments'), value: stats?.depts.length ?? '—', icon: 'grid', grad: 'g4' },
  ]

  return (
    <div className="dash">
      <div className="dash-head">
        <h1 className="dash-hi">{t('dash.hello')} {user?.name} 👋</h1>
        <p className="dash-sub">{t('dash.overview')}</p>
      </div>

      <div className="dash-tiles">
        {tiles.map((tile, i) => (
          <div className={`tile ${tile.grad}`} key={tile.label} style={{ animationDelay: `${i * 70}ms` }}>
            <div className="tile-ic"><StatIcon name={tile.icon} /></div>
            <div className="tile-val">{tile.value}</div>
            <div className="tile-lbl">{tile.label}</div>
            {tile.sub && <div className="tile-sub">{tile.sub}</div>}
          </div>
        ))}
      </div>

      <div className="dash-grid">
        <section className="card" style={{ animationDelay: '300ms' }}>
          <header className="card-h">{t('dash.recent')}</header>
          <ul className="log-list">
            {stats?.logs?.length ? stats.logs.slice(0, 7).map((l) => (
              <li key={l.id}>
                <span className="log-dot" />
                <span className="log-desc">{l.description}</span>
                <span className="log-when">{fmt(l.at)}</span>
              </li>
            )) : <li className="empty">{stats ? t('dash.empty_logs') : '…'}</li>}
          </ul>
        </section>

        <section className="card" style={{ animationDelay: '360ms' }}>
          <header className="card-h">{t('dash.pending_requests')}</header>
          <ul className="req-list">
            {stats?.resets?.length ? stats.resets.slice(0, 6).map((r) => (
              <li key={r.id}>
                <span className="req-avatar">{r.name?.[0] || '؟'}</span>
                <div className="req-meta">
                  <span className="req-name">{r.name || r.employee_no}</span>
                  <span className="req-no">{r.employee_no}</span>
                </div>
              </li>
            )) : <li className="empty">{stats ? t('dash.empty_requests') : '…'}</li>}
          </ul>
        </section>
      </div>
    </div>
  )
}