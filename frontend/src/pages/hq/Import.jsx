import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasePage.css'
import './Import.css'

// الاستيراد — لأخصائي التقارير – الإدارة بس
// تبويب 1: سجل Excel سابق (UC-23 / FR-94 إلى FR-98): رفع ← فحص ← تصحيحات ← استيراد
// تبويب 2: تقرير PDF سابق إلى الأرشيف (UC-24 / FR-99)

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const msgOf = async (e, t) => {
  const data = e?.response?.data
  if (data instanceof Blob) {
    try { return JSON.parse(await data.text()).message || t('hq.load_error') } catch { return t('hq.load_error') }
  }
  return data?.message || t('hq.load_error')
}

export default function Import() {
  const { t } = useTranslation()
  const [tab, setTab] = useState('excel')
  const [sites, setSites] = useState([])

  useEffect(() => {
    api.get('/hq/import/sites').then((r) => setSites(r.data)).catch(() => setSites([]))
  }, [])

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('imp.title')}</h1>
          <p className="dash-sub">{t('imp.sub')}</p>
        </div>
      </div>

      <div className="cp-tabs" role="tablist">
        {['excel', 'pdf'].map((k) => (
          <button key={k} role="tab" aria-selected={tab === k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>
            {t(`imp.tab_${k}`)}
          </button>
        ))}
      </div>

      {tab === 'excel' ? <ExcelImport sites={sites} /> : <LegacyPdf sites={sites} />}
    </div>
  )
}

// ===== سجل Excel =====
function ExcelImport({ sites }) {
  const { t, i18n } = useTranslation()
  const arrow = i18n.language?.startsWith('en') ? '→' : '←'
  const input = useRef(null)
  const [site, setSite] = useState('')
  const [file, setFile] = useState(null)
  const [check, setCheck] = useState(null)     // نتيجة الفحص
  const [show, setShow] = useState('all')
  const [accept, setAccept] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [done, setDone] = useState(null)       // نتيجة الاستيراد

  const reset = () => {
    setFile(null); setCheck(null); setAccept(false); setError(''); setDone(null); setShow('all')
    if (input.current) input.current.value = ''
  }

  const pick = (f) => {
    setError(''); setCheck(null); setDone(null)
    if (f && !f.name.toLowerCase().endsWith('.xlsx')) { setFile(null); setError(t('imp.only_xlsx')); return }
    setFile(f || null)
  }

  const runCheck = async () => {
    setBusy(true); setError('')
    try {
      const body = new FormData()
      body.append('file', file)
      body.append('site', site)
      const r = await api.post('/hq/import/check', body)
      setCheck(r.data); setAccept(false); setShow(r.data.counts.error ? 'error' : 'all')
    } catch (e) {
      setError(await msgOf(e, t))
    } finally {
      setBusy(false)
    }
  }

  const runImport = async () => {
    setBusy(true); setError('')
    try {
      const r = await api.post('/hq/import/run', { token: check.token, accept })
      setDone(r.data); setCheck(null)
    } catch (e) {
      setError(await msgOf(e, t))
    } finally {
      setBusy(false)
    }
  }

  const download = async () => {
    setBusy(true); setError('')
    try {
      const r = await api.get(`/hq/import/${check.token}/errors`, { responseType: 'blob' })
      const url = URL.createObjectURL(r.data)
      const a = document.createElement('a')
      a.href = url
      a.download = `${check.file.replace(/\.xlsx$/i, '')} - errors.xlsx`
      document.body.appendChild(a)
      a.click()
      a.remove()
      URL.revokeObjectURL(url)
    } catch (e) {
      setError(await msgOf(e, t))
    } finally {
      setBusy(false)
    }
  }

  // بعد الاستيراد
  if (done) {
    return (
      <section className="card im-done">
        <span className="im-check">✓</span>
        <h2>{t('imp.done_title', { n: done.created })}</h2>
        <div className="im-done-grid">
          <div><b className="lat">{done.open}</b><span>{t('imp.done_open')}</span></div>
          <div><b className="lat">{done.closed}</b><span>{t('imp.done_closed')}</span></div>
          <div><b className="lat">{done.skipped}</b><span>{t('imp.done_skipped')}</span></div>
        </div>
        <div className="ca-row im-center">
          <Link className="ca-btn ca-main" to="/registry">{t('imp.to_registry')}</Link>
          <Link className="ca-btn" to="/archive">{t('imp.to_archive')}</Link>
          <button className="ca-btn" onClick={reset}>{t('imp.another')}</button>
        </div>
      </section>
    )
  }

  const c = check?.counts
  const toImport = c ? c.total - c.duplicate : 0
  const rows = check ? check.rows.filter((r) => show === 'all' || r.status === show) : []

  return (
    <>
      {/* 1) الملف والحقل */}
      <section className="card im-form">
        <div className="im-step"><span className="lat">1</span>{t('imp.step_file')}</div>
        <div className="im-grid">
          <label className="im-field">
            <span>{t('imp.site')}</span>
            <select className="ib-select" value={site} disabled={!!check} onChange={(e) => setSite(e.target.value)}>
              <option value="">{t('imp.pick_site')}</option>
              {sites.map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
            </select>
          </label>
          <label className={`im-drop ${file ? 'has' : ''} ${check ? 'off' : ''}`}>
            <input ref={input} type="file" accept=".xlsx" disabled={!!check} onChange={(e) => pick(e.target.files?.[0])} />
            <span className="im-ic" aria-hidden="true">⇪</span>
            <span className="im-drop-t">{file ? file.name : t('imp.choose_xlsx')}</span>
            <small>{t('imp.xlsx_hint')}</small>
          </label>
        </div>
        {!check && (
          <div className="ca-row">
            <button className="ca-btn ca-main" disabled={busy || !file || !site} onClick={runCheck}>
              {busy ? t('imp.checking') : t('imp.check')}
            </button>
          </div>
        )}
        {error && !check && <div className="ca-error">{error}</div>}
      </section>

      {/* 2) نتيجة الفحص */}
      {check && (
        <section className="card im-result">
          <div className="im-step"><span className="lat">2</span>{t('imp.step_check', { y: check.year })}</div>

          <div className="im-tiles">
            {['all', 'ok', 'fix', 'error', 'duplicate'].map((k) => (
              <button key={k} className={`im-tile im-${k} ${show === k ? 'on' : ''}`} onClick={() => setShow(k)}>
                <b className="lat">{k === 'all' ? c.total : c[k]}</b>
                <span>{t(`imp.st.${k}`)}</span>
              </button>
            ))}
          </div>

          <div className="ov-table-wrap">
            <table className="ov-table im-table">
              <thead>
                <tr>
                  <th>{t('imp.col_row')}</th><th>{t('imp.col_ref')}</th><th>{t('imp.col_type')}</th>
                  <th>{t('imp.col_date')}</th><th>{t('imp.col_state')}</th><th>{t('imp.col_summary')}</th><th>{t('imp.col_notes')}</th>
                </tr>
              </thead>
              <tbody>
                {rows.length === 0 && <tr><td colSpan={7} className="ov-muted">{t('hq.none')}</td></tr>}
                {rows.map((r) => (
                  <tr key={r.row} className={`im-r-${r.status}`}>
                    <td className="lat">{r.row}</td>
                    <td className="lat">{r.reference_no || '—'}</td>
                    <td className="lat">{r.type || '—'}</td>
                    <td className="lat">{fmt(r.date)}</td>
                    <td>{r.open === null ? '—' : r.open ? t('imp.open') : t('imp.closed')}</td>
                    <td className="im-sum" dir="auto">{r.summary || '—'}</td>
                    <td className="im-notes">
                      {r.status === 'duplicate' && <span className="im-pill im-duplicate">{t('imp.st.duplicate')}</span>}
                      {r.status === 'ok' && <span className="im-pill im-ok">{t('imp.st.ok')}</span>}
                      {r.errors.map((e, i) => <div key={`e${i}`} className="im-err">✕ {e.msg}</div>)}
                      {r.fixes.map((f, i) => (
                        <div key={`f${i}`} className="im-fix">
                          ↺ <bdi dir="auto">{f.from}</bdi> {arrow} <bdi dir="auto">{f.to}</bdi> · {f.msg}
                        </div>
                      ))}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {/* 3) القرار */}
          <div className="im-step"><span className="lat">3</span>{t('imp.step_import')}</div>
          {c.error > 0 ? (
            <div className="im-block">
              <p>{t('imp.blocked', { n: c.error })}</p>
              <div className="ca-row">
                <button className="ca-btn ca-main" disabled={busy} onClick={download}>{t('imp.download_errors')}</button>
                <button className="ca-btn" onClick={reset}>{t('imp.new_file')}</button>
              </div>
            </div>
          ) : (
            <>
              {c.fix > 0 && (
                <label className="im-accept">
                  <input type="checkbox" checked={accept} onChange={(e) => setAccept(e.target.checked)} />
                  <span>{t('imp.accept', { n: c.fix })}</span>
                </label>
              )}
              <div className="ca-row">
                <button className="ca-btn ca-main" disabled={busy || toImport === 0 || (c.fix > 0 && !accept)} onClick={runImport}>
                  {busy ? t('imp.importing') : t('imp.import', { n: toImport })}
                </button>
                <button className="ca-btn" disabled={busy} onClick={reset}>{t('common.cancel')}</button>
              </div>
              {c.duplicate > 0 && <p className="ov-muted im-note">{t('imp.dup_note', { n: c.duplicate })}</p>}
            </>
          )}
          {error && <div className="ca-error">{error}</div>}
        </section>
      )}
    </>
  )
}

// ===== تقرير PDF سابق =====
function LegacyPdf({ sites }) {
  const { t } = useTranslation()
  const input = useRef(null)
  const [f, setF] = useState({ site: '', type: 'Weekly', period: '' })
  const [file, setFile] = useState(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [ok, setOk] = useState(false)

  const set = (k) => (v) => { setF((o) => ({ ...o, [k]: v })); setError(''); setOk(false) }
  const pick = (x) => {
    setOk(false); setError('')
    if (x && !x.name.toLowerCase().endsWith('.pdf')) { setFile(null); setError(t('imp.only_pdf')); return }
    setFile(x || null)
  }

  const send = async () => {
    setBusy(true); setError('')
    try {
      const body = new FormData()
      body.append('file', file)
      body.append('site', f.site)
      body.append('type', f.type)
      body.append('period', f.period.trim())
      await api.post('/hq/legacy-reports', body)
      setOk(true); setFile(null); setF((o) => ({ ...o, period: '' }))
      if (input.current) input.current.value = ''
    } catch (e) {
      setError(await msgOf(e, t))
    } finally {
      setBusy(false)
    }
  }

  const ready = file && f.site && f.period.trim()

  return (
    <section className="card im-form">
      <div className="im-grid">
        <label className="im-field">
          <span>{t('imp.site')}</span>
          <select className="ib-select" value={f.site} onChange={(e) => set('site')(e.target.value)}>
            <option value="">{t('imp.pick_site')}</option>
            {sites.map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
          </select>
        </label>
        <div className="im-field">
          <span>{t('imp.rtype')}</span>
          <div className="ov-seg">
            {['Weekly', 'Monthly'].map((k) => (
              <button key={k} aria-pressed={f.type === k} className={f.type === k ? 'on' : ''} onClick={() => set('type')(k)}>
                {t(`imp.rtype_${k}`)}
              </button>
            ))}
          </div>
        </div>
        <label className="im-field">
          <span>{t('imp.period')}</span>
          <input className="ib-select" value={f.period} maxLength={100} onChange={(e) => set('period')(e.target.value)}
            placeholder={f.type === 'Weekly' ? t('imp.period_w') : t('imp.period_m')} />
        </label>
        <label className={`im-drop ${file ? 'has' : ''}`}>
          <input ref={input} type="file" accept="application/pdf,.pdf" onChange={(e) => pick(e.target.files?.[0])} />
          <span className="im-ic" aria-hidden="true">⇪</span>
          <span className="im-drop-t">{file ? file.name : t('imp.choose_pdf')}</span>
          <small>{t('imp.pdf_hint')}</small>
        </label>
      </div>

      <div className="ca-row">
        <button className="ca-btn ca-main" disabled={busy || !ready} onClick={send}>{busy ? t('imp.adding') : t('imp.add_pdf')}</button>
      </div>
      {error && <div className="ca-error">{error}</div>}
      {ok && <p className="im-ok-msg">✓ {t('imp.pdf_done')} <Link to="/archive">{t('imp.to_archive')}</Link></p>}
    </section>
  )
}