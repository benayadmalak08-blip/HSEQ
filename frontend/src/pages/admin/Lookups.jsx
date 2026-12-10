import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import './Lookups.css'

// القوائم الثابتة الأربع: إضافة وتعديل وإيقاف (بدل الحذف)
// key: مفتاح الاسم في الترجمة · url: رابط السيرفر · list: اسم البيانات في رد السيرفر
// code: طول الرمز (للحقول وأنواع البلاغات) · id: المفتاح · upper: الرمز بحروف كبيرة
const LISTS = [
  { key: 'sites', url: '/admin/sites', list: 'sites', code: 10, id: 'code' },
  { key: 'departments', url: '/admin/departments', list: 'departments', id: 'id' },
  { key: 'rules', url: '/admin/golden-rules', list: 'golden_rules', id: 'id' },
  { key: 'types', url: '/admin/case-types', list: 'case_types', code: 5, id: 'code', upper: true },
]

// العنصر مفعّل؟ (قاعدة البيانات ترجع 1 أو 0، وأحيانًا "1" أو "0")
const isOn = (x) => x.is_active === undefined || Number(x.is_active) === 1

// توحيد الحروف العربية في البحث
const norm = (x = '') => x.toLowerCase().trim()
  .replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي')

const I = {
  plus: <path d="M12 5v14M5 12h14" />,
  edit: <><path d="M4 20h4L19 9l-4-4L4 16z" /><path d="M14 6l4 4" /></>,
  check: <path d="M5 12.5l4.5 4.5L19 7" />,
  x: <path d="M6 6l12 12M18 6L6 18" />,
  search: <><circle cx="11" cy="11" r="7" /><path d="M20 20l-4-4" /></>,
  power: <><path d="M12 3v8" /><path d="M6.3 7.5a8 8 0 1 0 11.4 0" /></>,
}
const Ic = ({ n }) => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8"
    strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{I[n]}</svg>
)

// بطاقة وحدة لكل قائمة
function ListCard({ cfg, delay, say }) {
  const { t } = useTranslation()
  const [items, setItems] = useState(null)   // null = جاري التحميل
  const [q, setQ] = useState('')
  const [edit, setEdit] = useState(null)     // { id, name } العنصر اللي نعدلو فيه
  const [add, setAdd] = useState(null)       // { code, name } العنصر الجديد
  const [busy, setBusy] = useState(false)

  const load = () => api.get(cfg.url).then((r) => setItems(r.data[cfg.list])).catch(() => setItems([]))
  useEffect(() => { load() }, [])

  const errMsg = (e) =>
    Object.values(e?.response?.data?.errors || {})?.[0]?.[0] || e?.response?.data?.message || t('users.error')

  // يمنع التكرار قبل ما نبعتو للسيرفر (بدون فرق بين الحروف الكبيرة والصغيرة)
  const taken = (field, value, exceptId) =>
    items?.some((x) => x[cfg.id] !== exceptId && norm(x[field] || '') === norm(value))

  const saveAdd = async (e) => {
    e.preventDefault()
    if (cfg.code && taken('code', add.code)) return say(t('lists.code_taken'), true)
    if (taken('name', add.name)) return say(t('lists.name_taken'), true)
    setBusy(true)
    try {
      const body = cfg.code ? { code: add.code.trim(), name: add.name.trim() } : { name: add.name.trim() }
      await api.post(cfg.url, body)
      say(t('lists.added'))
      setAdd(null)
      load()
    } catch (err) { say(errMsg(err), true) } finally { setBusy(false) }
  }

  const saveEdit = async (e) => {
    e.preventDefault()
    if (taken('name', edit.name, edit.id)) return say(t('lists.name_taken'), true)
    setBusy(true)
    try {
      await api.patch(`${cfg.url}/${encodeURIComponent(edit.id)}`, { name: edit.name.trim() })
      say(t('lists.saved'))
      setEdit(null)
      load()
    } catch (err) { say(errMsg(err), true) } finally { setBusy(false) }
  }

  // إيقاف العنصر أو إعادة تفعيله (بدل الحذف)
  const toggle = async (x) => {
    setBusy(true)
    try {
      const r = await api.post(`${cfg.url}/${encodeURIComponent(x[cfg.id])}/toggle-active`)
      say(t(r.data.is_active ? 'lists.enabled' : 'lists.disabled'))
      load()
    } catch (err) { say(errMsg(err), true) } finally { setBusy(false) }
  }

  const shown = items?.filter((x) => !q || norm(x.name).includes(norm(q)) || norm(x.code || '').includes(norm(q)))

  return (
    <section className="lk-card" style={{ animationDelay: `${delay}ms` }}>
      <header className="lk-h">
        <h3>{t(`lists.${cfg.key}`)} {items && <span className="lk-count" title={t('lists.active_count')}>{items.filter(isOn).length}</span>}</h3>
        <button className="lk-add" onClick={() => { setAdd({ code: '', name: '' }); setEdit(null) }} disabled={!!add}>
          <Ic n="plus" />{t('lists.add')}
        </button>
      </header>

      {/* بحث داخل القائمة (مفيد للأقسام لأنها طويلة) */}
      {items?.length > 6 && (
        <label className="lk-search">
          <Ic n="search" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('lists.search')} />
        </label>
      )}

      <ul className="lk-list">
        {/* سطر الإضافة */}
        {add && (
          <li className="lk-row editing">
            <form onSubmit={saveAdd}>
              {cfg.code && (
                <input className="lk-code-in" required maxLength={cfg.code} dir="ltr" placeholder={t('lists.code')}
                  value={add.code} onChange={(e) => setAdd({ ...add, code: cfg.upper ? e.target.value.toUpperCase() : e.target.value })} autoFocus />
              )}
              <input required maxLength={150} placeholder={t('lists.name')} value={add.name}
                onChange={(e) => setAdd({ ...add, name: e.target.value })} autoFocus={!cfg.code} />
              <button className="lk-ic ok" disabled={busy} aria-label={t('common.save')} title={t('common.save')}><Ic n="check" /></button>
              <button type="button" className="lk-ic" onClick={() => setAdd(null)} aria-label={t('common.cancel')} title={t('common.cancel')}><Ic n="x" /></button>
            </form>
          </li>
        )}

        {/* هيكل التحميل */}
        {items === null && [0, 1, 2, 3].map((i) => <li key={i} className="lk-row"><span className="sk" /></li>)}
        {shown?.length === 0 && !add && <li className="lk-empty">{t('lists.none')}</li>}

        {shown?.map((x, i) => (
          <li key={x[cfg.id]} className={`lk-row ${edit?.id === x[cfg.id] ? 'editing' : ''} ${isOn(x) ? '' : 'off'}`} style={{ animationDelay: `${i * 15}ms` }}>
            {edit?.id === x[cfg.id] ? (
              <form onSubmit={saveEdit}>
                {cfg.code && <span className="lk-code">{x.code}</span>}
                <input required maxLength={150} value={edit.name} autoFocus
                  onChange={(e) => setEdit({ ...edit, name: e.target.value })} />
                <button className="lk-ic ok" disabled={busy} aria-label={t('common.save')} title={t('common.save')}><Ic n="check" /></button>
                <button type="button" className="lk-ic" onClick={() => setEdit(null)} aria-label={t('common.cancel')} title={t('common.cancel')}><Ic n="x" /></button>
              </form>
            ) : (
              <>
                {cfg.code && <span className="lk-code">{x.code}</span>}
                <span className="lk-name">{x.name}</span>
                {!isOn(x) && <span className="lk-off">{t('lists.off')}</span>}
                <button className="lk-ic" onClick={() => { setEdit({ id: x[cfg.id], name: x.name }); setAdd(null) }}
                  aria-label={t('lists.edit')} title={t('lists.edit')}><Ic n="edit" /></button>
                <button className={`lk-ic ${isOn(x) ? 'stop' : 'ok'}`} disabled={busy} onClick={() => toggle(x)}
                  aria-label={isOn(x) ? t('lists.disable') : t('lists.enable')}
                  title={isOn(x) ? t('lists.disable_hint') : t('lists.enable')}><Ic n="power" /></button>
              </>
            )}
          </li>
        ))}
      </ul>
    </section>
  )
}

export default function Lookups() {
  const { t } = useTranslation()
  const [toast, setToast] = useState(null)
  const say = (text, bad = false) => {
    setToast({ text, bad })
    setTimeout(() => setToast(null), 3500)
  }

  return (
    <div className="lk">
      <header className="lk-head">
        <h1>{t('lists.title')}</h1>
        <p>{t('lists.sub')}</p>
      </header>

      <div className="lk-grid">
        {LISTS.map((cfg, i) => <ListCard key={cfg.key} cfg={cfg} delay={i * 70} say={say} />)}
      </div>

      {toast && <div className={`lk-toast ${toast.bad ? 'bad' : ''}`} role="status">{toast.text}</div>}
    </div>
  )
}