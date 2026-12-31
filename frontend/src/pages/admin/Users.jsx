import { useEffect, useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../context/AuthContext'
import api from '../../services/api'
import ConfirmModal from '../../components/ConfirmModal'
import './Users.css'

// مفاتيح الأدوار (أسماؤها في ملفات الترجمة roles.*)
export const ROLE_KEYS = [
  'SiteReportsSpecialist', 'SiteHSEQCoordinator', 'HQReportsSpecialist', 'HQCoordinator',
  'Monitor', 'DepartmentManager', 'QualityCoordinator', 'SystemAdmin',
]
const SITE_ROLES = ['SiteReportsSpecialist', 'SiteHSEQCoordinator']

// FR-124: أسباب تعطيل حساب مدير النظام
const ADMIN_REASONS = ['inactive', 'not_needed', 'security', 'other']

// توحيد الحروف العربية في البحث: أحمد = احمد، فاطمة = فاطمه
const norm = (x = '') => x.toLowerCase().trim()
  .replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي').replace(/[\u064B-\u0652]/g, '')

const DAY = 24 * 60 * 60 * 1000
const daysSince = (d) => (d ? Math.floor((Date.now() - new Date(d)) / DAY) : Infinity)

// تنسيق التاريخ والوقت حسب اللغة
function fmtDate(s, lng) {
  if (!s) return '—'
  const d = new Date(s)
  const loc = lng?.startsWith('en') ? 'en-GB' : 'ar-LY'
  return d.toLocaleDateString(loc, { day: '2-digit', month: '2-digit', year: 'numeric' }) +
    ' · ' + d.toLocaleTimeString(loc, { hour: '2-digit', minute: '2-digit' })
}

// الأيقونات
const I = {
  plus: <path d="M12 5v14M5 12h14" />,
  search: <><circle cx="11" cy="11" r="7" /><path d="M20 20l-4-4" /></>,
  edit: <><path d="M4 20h4L19 9l-4-4L4 16z" /><path d="M14 6l4 4" /></>,
  power: <><path d="M12 3v8" /><path d="M6.3 7.5a8 8 0 1 0 11.4 0" /></>,
  mail: <><rect x="3.5" y="5.5" width="17" height="13" rx="2" /><path d="M4 7l8 6 8-6" /></>,
  x: <path d="M6 6l12 12M18 6L6 18" />,
}
const Ic = ({ n }) => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8"
    strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{I[n]}</svg>
)

export default function Users() {
  const { t, i18n } = useTranslation()
  const { user: me } = useAuth()

  const [users, setUsers] = useState(null) // null = جاري التحميل
  const [sites, setSites] = useState([])
  const [q, setQ] = useState('')
  const [roleF, setRoleF] = useState('')
  const [statusF, setStatusF] = useState('')
  const [toast, setToast] = useState(null)

  const [form, setForm] = useState(null)      // نافذة الإضافة أو تعديل الدور
  const [confirm, setConfirm] = useState(null) // تأكيد التفعيل أو التعطيل
  const [mailEdit, setMailEdit] = useState(null) // نافذة تعديل البريد: { user, email }
  const [busy, setBusy] = useState(false)

  // التحميل: البيانات تظهر أول ما توصل من السيرفر
  const load = () => {
    api.get('/admin/users').then((r) => setUsers(r.data.users)).catch(() => setUsers([]))
  }
  useEffect(() => {
    load()
    api.get('/admin/sites').then((r) => setSites(r.data.sites)).catch(() => {})
  }, [])

  // الحقول المفعّلة بس (الحقل الموقوف ما يطلعش في النماذج)
  const activeSites = sites.filter((s) => Number(s.is_active ?? 1) === 1)

  // رسالة صغيرة تطلع تحت وتختفي بعد 3.5 ثانية
  const say = (text, bad = false) => {
    setToast({ text, bad })
    setTimeout(() => setToast(null), 3500)
  }
  const errMsg = (e) =>
    e?.response?.data?.message ||
    Object.values(e?.response?.data?.errors || {})?.[0]?.[0] ||
    t('users.error')

  // حالة الحساب: نشط، معطّل، أو «غير نشط» لمدير نظام لم يدخل 30 يومًا (FR-121)
  const statusOf = (u) => {
    if (!u.is_active) return 'off'
    if (u.role === 'SystemAdmin' && daysSince(u.last_login_at) >= 30) return 'idle'
    return 'on'
  }

  // FR-118: آخر حساب مفعّل بدوره في الإدارة ما يتعطّلش وما يتبدّلش دوره.
  // أدوار الحقل مستثناة: لكل حقل أخصائي واحد ومنسق واحد، فيُعطَّل الحالي قبل إضافة البديل
  const isLastActive = (u) => u.is_active && !SITE_ROLES.includes(u.role) &&
    users.filter((x) => x.is_active && x.role === u.role).length <= 1

  // FR-116 وFR-122 وFR-118: متى يُقفل التعديل على حساب، ولماذا
  const lockReason = (u) => {
    if (u.id === me?.id) return t('users.lock_self')
    if (u.role === 'SystemAdmin' && daysSince(u.last_login_at) < 30) return t('users.lock_admin')
    if (isLastActive(u)) return t('users.lock_last')
    return null
  }

  // البحث والفلترة
  const rows = useMemo(() => {
    if (!users) return null
    const s = norm(q)
    return users.filter((u) =>
      (!s || norm(u.name).includes(s) || u.employee_no.includes(s) || norm(u.email).includes(s)) &&
      (!roleF || u.role === roleF) &&
      (!statusF || statusOf(u) === statusF))
  }, [users, q, roleF, statusF])

  // ===== الإجراءات =====
  const submitForm = async (e) => {
    e.preventDefault()
    setBusy(true)
    const body = { ...form.data }
    if (!SITE_ROLES.includes(body.role)) body.site_code = null
    try {
      if (form.mode === 'add') {
        const r = await api.post('/admin/users', body)
        // النظام يبعت كلمة المرور الأولى لبريد الموظف؛ مدير النظام ما يشوفهاش
        if (r.data.mail_sent) say(t('users.added_mail'))
        else say(t('users.added_nomail'), true)
      } else {
        await api.patch(`/admin/users/${form.user.id}`, { role: body.role, site_code: body.site_code })
        say(t('users.role_saved'))
      }
      setForm(null)
      load()
    } catch (err) {
      say(errMsg(err), true)
    } finally {
      setBusy(false)
    }
  }

  const runConfirm = async () => {
    const { user: u, reason } = confirm
    setBusy(true)
    try {
      const r = await api.post(`/admin/users/${u.id}/toggle-active`, { is_active: !u.is_active, reason })
      // صاحب الحساب ينبلّغ بالبريد؛ لو تعذّر الإرسال نقولو لمدير النظام
      const done = u.is_active ? t('users.disabled') : t('users.enabled')
      if (r.data.mail_sent) say(`${done} ${t('users.status_mailed')}`)
      else say(`${done} ${t('users.status_nomail')}`, true)
      setConfirm(null)
      load()
    } catch (err) {
      say(errMsg(err), true)
    } finally {
      setBusy(false)
    }
  }

  // تعديل البريد الإلكتروني: يتحفظ، ويوصل بريد للجديد وتنبيه للقديم
  const saveMail = async (e) => {
    e.preventDefault()
    setBusy(true)
    try {
      const r = await api.patch(`/admin/users/${mailEdit.user.id}/email`, { email: mailEdit.email.trim() })
      say(r.data.mail_sent ? t('users.mail_saved') : t('users.mail_saved_nomail'), !r.data.mail_sent)
      setMailEdit(null)
      load()
    } catch (err) {
      say(errMsg(err), true)
    } finally {
      setBusy(false)
    }
  }

  const openAdd = () => setForm({
    mode: 'add',
    data: { employee_no: '', name: '', first_name_en: '', email: '', role: 'SiteReportsSpecialist', site_code: '' },
  })
  const openRole = (u) => setForm({ mode: 'role', user: u, data: { role: u.role, site_code: u.site_code || '' } })
  const setF = (k, v) => setForm((f) => ({ ...f, data: { ...f.data, [k]: v } }))

  const needsReason = confirm && confirm.user.is_active && confirm.user.role === 'SystemAdmin'

  return (
    <div className="us">
      <header className="us-head">
        <div>
          <h1>{t('users.title')}</h1>
          <p>{t('users.sub')}</p>
        </div>
        <button className="us-btn solid" onClick={openAdd}><Ic n="plus" />{t('users.add')}</button>
      </header>

      {/* البحث والفلاتر */}
      <div className="us-tools">
        <label className="us-search">
          <Ic n="search" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('users.search')} />
        </label>
        <select value={roleF} onChange={(e) => setRoleF(e.target.value)} aria-label={t('users.role')}>
          <option value="">{t('users.all_roles')}</option>
          {ROLE_KEYS.map((k) => <option key={k} value={k}>{t(`roles.${k}`)}</option>)}
        </select>
        <select value={statusF} onChange={(e) => setStatusF(e.target.value)} aria-label={t('users.status')}>
          <option value="">{t('users.all_status')}</option>
          <option value="on">{t('users.on')}</option>
          <option value="idle">{t('users.idle')}</option>
          <option value="off">{t('users.off')}</option>
        </select>
      </div>

      {/* الجدول */}
      <div className="us-card">
        <table className="us-table">
          <thead>
            <tr>
              <th>{t('users.name')}</th>
              <th>{t('users.no')}</th>
              <th>{t('users.role')}</th>
              <th>{t('users.place')}</th>
              <th>{t('users.last_login')}</th>
              <th>{t('users.status')}</th>
              <th aria-label={t('users.actions')} />
            </tr>
          </thead>
          <tbody>
            {rows === null && [0, 1, 2, 3, 4].map((i) => (
              <tr key={i} className="sk-row"><td colSpan={7}><span className="sk" /></td></tr>
            ))}
            {rows?.length === 0 && (
              <tr><td colSpan={7} className="us-empty">{t('users.none')}</td></tr>
            )}
            {rows?.map((u, i) => {
              const st = statusOf(u)
              const lock = lockReason(u)
              return (
                <tr key={u.id} style={{ animationDelay: `${i * 15}ms` }}>
                  <td>
                    <div className="us-name">
                      <span className="us-av">{u.name.trim()[0]}</span>
                      <div>
                        <b>{u.name}</b>
                        <small className="lat">{u.email}</small>
                      </div>
                      {u.id === me?.id && <span className="us-you">{t('users.you')}</span>}
                    </div>
                  </td>
                  <td className="mono">{u.employee_no}</td>
                  <td>{t(`roles.${u.role}`)}</td>
                  <td>{u.site_code ? <span className="lat">{u.site_code}</span> : t('users.hq')}</td>
                  <td className="us-muted">{fmtDate(u.last_login_at, i18n.language)}</td>
                  <td>
                    <span className={`pill p-${st}`}><span className="dot" />
                      {st === 'on' ? t('users.on') : st === 'idle' ? t('users.idle') : t('users.off')}
                    </span>
                  </td>
                  <td>
                    <div className="us-acts" title={lock || ''}>
                      {/* البريد يتعدّل لأي حساب، حتى المقفول دوره */}
                      <button className="us-ic" onClick={() => setMailEdit({ user: u, email: u.email || '' })}
                        aria-label={t('users.edit_email')} title={t('users.edit_email')}><Ic n="mail" /></button>
                      <button className="us-ic" disabled={!!lock} onClick={() => openRole(u)}
                        aria-label={t('users.edit_role')} title={t('users.edit_role')}><Ic n="edit" /></button>
                      <button className={`us-ic ${u.is_active ? 'danger' : 'ok'}`} disabled={!!lock}
                        onClick={() => setConfirm({ user: u, reason: '' })}
                        aria-label={u.is_active ? t('users.disable') : t('users.enable')}
                        title={u.is_active ? t('users.disable') : t('users.enable')}><Ic n="power" /></button>
                    </div>
                  </td>
                </tr>
              )
            })}
          </tbody>
        </table>
      </div>

      {/* نافذة الإضافة / تعديل الدور */}
      {form && (
        <div className="us-overlay" onClick={() => !busy && setForm(null)}>
          <form className="us-modal" onClick={(e) => e.stopPropagation()} onSubmit={submitForm}>
            <div className="us-mh">
              <h3>{form.mode === 'add' ? t('users.add') : `${t('users.edit_role')} — ${form.user.name}`}</h3>
              <button type="button" className="us-ic" onClick={() => setForm(null)} aria-label={t('common.close')}><Ic n="x" /></button>
            </div>

            {form.mode === 'add' && (
              <div className="us-grid">
                <label>{t('users.no')}
                  <input required className="lat" value={form.data.employee_no} onChange={(e) => setF('employee_no', e.target.value)} />
                </label>
                <label>{t('users.full_name')}
                  <input required value={form.data.name} onChange={(e) => setF('name', e.target.value)} />
                </label>
                <label>{t('users.first_en')}
                  <input required dir="ltr" className="lat" value={form.data.first_name_en} onChange={(e) => setF('first_name_en', e.target.value)} />
                </label>
                <label>{t('users.email')}
                  <input required type="email" dir="ltr" className="lat" value={form.data.email} onChange={(e) => setF('email', e.target.value)} />
                </label>
              </div>
            )}

            <div className="us-grid">
              <label>{t('users.role')}
                <select value={form.data.role} onChange={(e) => setF('role', e.target.value)}>
                  {ROLE_KEYS.map((k) => <option key={k} value={k}>{t(`roles.${k}`)}</option>)}
                </select>
              </label>
              {/* FR-112: الحقل إلزامي لأدوار الحقل فقط، والحقول الموقوفة ما تطلعش */}
              {SITE_ROLES.includes(form.data.role) ? (
                <label>{t('users.site')}
                  <select required value={form.data.site_code} onChange={(e) => setF('site_code', e.target.value)}>
                    <option value="">{t('users.pick_site')}</option>
                    {activeSites.map((s) => <option key={s.code} value={s.code}>{s.code} — {s.name}</option>)}
                  </select>
                </label>
              ) : (
                <label>{t('users.place')}
                  <input disabled value={t('users.hq')} />
                </label>
              )}
            </div>

            <div className="us-mf">
              <button type="button" className="us-btn" onClick={() => setForm(null)}>{t('common.cancel')}</button>
              <button className="us-btn solid" disabled={busy}>{busy ? '…' : t('common.save')}</button>
            </div>
          </form>
        </div>
      )}

      {/* تأكيد التفعيل والتعطيل */}
      {confirm && !needsReason && (
        <ConfirmModal
          open
          danger={confirm.user.is_active}
          title={confirm.user.is_active ? t('users.disable') : t('users.enable')}
          message={`${confirm.user.name} (${confirm.user.employee_no}) — ${t('users.status_note')}`}
          confirmText={busy ? '…' : t('common.confirm')}
          cancelText={t('common.cancel')}
          onConfirm={runConfirm}
          onCancel={() => setConfirm(null)}
        />
      )}

      {/* FR-124: تعطيل مدير نظام يحتاج سببًا من أربعة */}
      {needsReason && (
        <div className="us-overlay" onClick={() => !busy && setConfirm(null)}>
          <div className="us-modal" onClick={(e) => e.stopPropagation()}>
            <div className="us-mh"><h3>{t('users.disable_admin')} — {confirm.user.name}</h3></div>
            <div className="us-reasons">
              {ADMIN_REASONS.map((r) => (
                <label key={r} className={confirm.pick === r ? 'on' : ''}>
                  <input type="radio" name="reason" checked={confirm.pick === r}
                    onChange={() => setConfirm((c) => ({ ...c, pick: r, reason: r === 'other' ? '' : t(`users.reasons.${r}`) }))} />
                  {t(`users.reasons.${r}`)}
                </label>
              ))}
              {confirm.pick === 'other' && (
                <input className="us-other" placeholder={t('users.write_reason')} value={confirm.reason}
                  onChange={(e) => setConfirm((c) => ({ ...c, reason: e.target.value }))} />
              )}
            </div>
            <div className="us-mf">
              <button type="button" className="us-btn" onClick={() => setConfirm(null)}>{t('common.cancel')}</button>
              <button className="us-btn danger" disabled={busy || !confirm.reason?.trim()} onClick={runConfirm}>
                {t('users.disable')}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* نافذة تعديل البريد الإلكتروني */}
      {mailEdit && (
        <div className="us-overlay" onClick={() => !busy && setMailEdit(null)}>
          <form className="us-modal" onClick={(e) => e.stopPropagation()} onSubmit={saveMail}>
            <div className="us-mh">
              <h3>{t('users.edit_email')} — {mailEdit.user.name}</h3>
              <button type="button" className="us-ic" onClick={() => setMailEdit(null)} aria-label={t('common.close')}><Ic n="x" /></button>
            </div>
            <div className="us-grid us-one">
              <label>{t('users.current_email')}
                <input disabled dir="ltr" className="lat" value={mailEdit.user.email || '—'} />
              </label>
              <label>{t('users.new_email')}
                <input required autoFocus type="email" dir="ltr" className="lat" value={mailEdit.email}
                  onChange={(e) => setMailEdit((m) => ({ ...m, email: e.target.value }))} />
              </label>
            </div>
            <p className="us-note">{t('users.email_note')}</p>
            <div className="us-mf">
              <button type="button" className="us-btn" onClick={() => setMailEdit(null)}>{t('common.cancel')}</button>
              <button className="us-btn solid"
                disabled={busy || !mailEdit.email.trim() || mailEdit.email.trim().toLowerCase() === (mailEdit.user.email || '').toLowerCase()}>
                {busy ? '…' : t('common.save')}
              </button>
            </div>
          </form>
        </div>
      )}

      {toast && <div className={`us-toast ${toast.bad ? 'bad' : ''}`} role="status">{toast.text}</div>}
    </div>
  )
}