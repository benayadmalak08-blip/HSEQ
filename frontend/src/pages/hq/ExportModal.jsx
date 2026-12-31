import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import { PERIODS, periodRange } from './period'

// UC-52: نافذة تصدير سجل البلاغات إلى Excel
// تتفتح بنفس تصفية الصفحة، ويقدر المستخدم يبدّلها، وتوريه عدد البلاغات قبل التصدير

const DOMAINS = ['Safety', 'Health', 'Environment']
const STATUSES = ['all', 'open', 'closed']

export default function ExportModal({ initial, sites, onClose }) {
    const { t, i18n } = useTranslation()
  const [lang, setLang] = useState(i18n.language?.startsWith('en') ? 'en' : 'ar')
  const [f, setF] = useState(initial)   // { period, from, to, status, site, domain, q }
  const [count, setCount] = useState({ key: null, n: null })
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  const set = (k) => (v) => { setF((old) => ({ ...old, [k]: v })); setError('') }

  const params = {
    ...periodRange(f.period, f.from, f.to),
    ...(f.status !== 'all' && { status: f.status }),
    ...(f.site && { site: f.site }),
    ...(f.domain && { domain: f.domain }),
    ...(f.q && { q: f.q }),
  }
  const key = JSON.stringify(params)
  const n = count.key === key ? count.n : null   // null = يحسب

  // عدد البلاغات اللي بتطلع في الملف (نفس رابط السجل، نقروا total بس)
  useEffect(() => {
    const p = JSON.parse(key)
    api.get('/hq/registry', { params: { ...p, page: 1 } })
      .then((r) => setCount({ key, n: r.data.total }))
      .catch(() => setCount({ key, n: false }))
  }, [key])

  const exportXlsx = async () => {
    setBusy(true)
    setError('')
    try {
      const r = await api.get('/hq/registry/export', { params: { ...params, lang }, responseType: 'blob' })
      const url = URL.createObjectURL(r.data)
      const a = document.createElement('a')
      a.href = url
      a.download = `HSEQ-Registry-${new Date().toISOString().slice(0, 10)}.xlsx`
      document.body.appendChild(a)
      a.click()
      a.remove()
      URL.revokeObjectURL(url)
      onClose()
    } catch (e) {
      // الخطأ يجي كـ Blob ← نقروه نص باش نطلعوا الرسالة (2أ: لا نتائج)
      let msg = t('hq.load_error')
      try { msg = JSON.parse(await e.response.data.text()).message || msg } catch { /* يقعد الافتراضي */ }
      setError(msg)
    } finally {
      setBusy(false)
    }
  }

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="ov-modal ex-modal" role="dialog" aria-modal="true" aria-labelledby="ex-title" onClick={(e) => e.stopPropagation()}>
        <div className="ov-modal-h">
          <h3 id="ex-title">{t('hq.registry.export_title')}</h3>
          <button className="ov-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        </div>

        <div className="ex-body">
          {/* الفترة */}
          <div>
            <p className="ex-lbl">{t('hq.registry.period')}</p>
            <div className="ov-seg ex-seg">
              {PERIODS.map((p) => (
                <button key={p} aria-pressed={f.period === p} className={f.period === p ? 'on' : ''} onClick={() => set('period')(p)}>
                  {t(`hq.registry.per.${p}`)}
                </button>
              ))}
            </div>
            {f.period === 'custom' && (
              <div className="ex-2">
                <label>{t('hq.registry.from')}<input type="date" className="ib-select" value={f.from} max={f.to || undefined} onChange={(e) => set('from')(e.target.value)} /></label>
                <label>{t('hq.registry.to')}<input type="date" className="ib-select" value={f.to} min={f.from || undefined} onChange={(e) => set('to')(e.target.value)} /></label>
              </div>
            )}
          </div>

          {/* الحالة */}
          <div>
            <p className="ex-lbl">{t('hq.col.status')}</p>
            <div className="ov-seg ex-seg">
              {STATUSES.map((s) => (
                <button key={s} aria-pressed={f.status === s} className={f.status === s ? 'on' : ''} onClick={() => set('status')(s)}>
                  {s === 'all' ? t('hq.kind.all') : t(`hq.registry.status.${s}`)}
                </button>
              ))}
            </div>
          </div>

          {/* الحقل والمجال */}
          <div className="ex-2">
            <label>{t('hq.col.site')}
              <select className="ib-select" value={f.site} onChange={(e) => set('site')(e.target.value)}>
                <option value="">{t('hq.all_sites')}</option>
                {sites.map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
              </select>
            </label>
            <label>{t('hq.f.domain')}
              <select className="ib-select" value={f.domain} onChange={(e) => set('domain')(e.target.value)}>
                <option value="">{t('hq.registry.all_domains')}</option>
                {DOMAINS.map((d) => <option key={d} value={d}>{t(`hq.domain.${d}`)}</option>)}
              </select>
            </label>
          </div>
           {/* لغة الملف */}
          <div>
            <p className="ex-lbl">{t('export_lang.title')}</p>
            <div className="ov-seg ex-seg">
              {['ar', 'en'].map((l) => (
                <button key={l} aria-pressed={lang === l} className={lang === l ? 'on' : ''} onClick={() => setLang(l)}>
                  {t(`export_lang.${l}`)}
                </button>
              ))}
            </div>
          </div>
          {f.q && <p className="ov-muted ex-q">{t('hq.registry.with_search', { q: f.q })}</p>}

          {/* العدد قبل التصدير */}
          <div className="ex-count" aria-live="polite" aria-atomic="true">
            {n === null ? t('hq.loading') : n === false ? t('hq.load_error')
              : n === 0 ? t('hq.registry.export_none') : t('hq.registry.export_count', { n })}
          </div>
          {error && <div className="ca-error">{error}</div>}

          <div className="ca-row">
            <button className="ca-btn ca-main" disabled={busy || !n} onClick={exportXlsx}>
              {busy ? t('hq.registry.exporting') : t('hq.registry.export_go')}
            </button>
            <button className="ca-btn" onClick={onClose}>{t('common.cancel')}</button>
          </div>
        </div>
      </div>
    </div>,
    document.body,
  )
}
