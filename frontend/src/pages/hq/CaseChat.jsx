import { useEffect, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'

// المحادثة في صفحة البلاغ (FR-76 إلى FR-81، BR-22)
// الرسائل بترتيبها مع الاسم والدور والوقت، والمرحلة فاصل من النظام كل ما تتغير، ولا تُعدَّل ولا تُحذف

const fmtTime = (d) => (d ? `${String(d).slice(0, 10).split('-').reverse().join('/')} ${String(d).slice(11, 16)}` : '')

export default function CaseChat({ type = 'case', id }) {
  const { t } = useTranslation()
  const key = `${type}:${id}`
  const [res, setRes] = useState({ key: null, data: null })
  const [text, setText] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const listRef = useRef(null)

  const d = res.key === key ? res.data : null   // null = يحمّل، false = خطأ

  // التحميل أول مرة، وبعدها كل 20 ثانية باش تظهر رسائل الحقل الجديدة
  useEffect(() => {
    const load = () => api.get(`/hq/threads/${type}/${id}/messages`)
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes((old) => (old.key === key ? old : { key, data: false })))
    load()
    const timer = setInterval(load, 20000)
    return () => clearInterval(timer)
  }, [type, id, key])

  // ينزل لآخر رسالة كل ما يتغير عدد الرسائل
  const count = d?.messages?.length ?? 0
  useEffect(() => {
    if (listRef.current) listRef.current.scrollTop = listRef.current.scrollHeight
  }, [count])

  const send = async () => {
    const msg = text.trim()
    if (!msg) return
    setBusy(true)
    setError('')
    try {
      const r = await api.post(`/hq/threads/${type}/${id}/messages`, { text: msg })
      setRes({ key, data: r.data })
      setText('')
    } catch (e) {
      setError(e.response?.data?.message || t('hq.load_error'))
    } finally {
      setBusy(false)
    }
  }

  // كل ما تتغير المرحلة يطلع فاصل من النظام باسمها (FR-78)، ورسائل النظام نفسها تبين التغيّر
  const items = (messages) => {
    const out = []
    let stage = null
    for (const m of messages) {
      if (m.is_system) out.push({ kind: 'note', key: `s${m.id}`, text: m.text, at: m.sent_at })
      else {
        if (m.stage_at_time && m.stage_at_time !== stage) {
          out.push({ kind: 'note', key: `d${m.id}`, text: t(`hq.stage.${m.stage_at_time}`), at: null })
        }
        out.push({ kind: 'msg', key: `m${m.id}`, m })
      }
      stage = m.stage_at_time
    }
    return out
  }

  if (d === null) return <div className="card ov-muted ov-pad">{t('hq.loading')}</div>
  if (d === false) return <div className="card ov-error ov-pad">{t('hq.load_error')}</div>

  return (
    <section className="card ch">
      <div className="ch-list" ref={listRef}>
        {d.messages.length === 0 && <div className="ov-empty ov-pad">{t('hq.chat.empty')}</div>}
        {items(d.messages).map((it) => (
          it.kind === 'note' ? (
            <div key={it.key} className="ch-sys">
              <span>{it.text}</span>
              {it.at && <small className="lat">{fmtTime(it.at)}</small>}
            </div>
          ) : (
            <div key={it.key} className={`ch-msg ${it.m.mine ? 'mine' : ''}`}>
              <div className="ch-meta">
                <b>{it.m.mine ? t('hq.chat.you') : (it.m.user?.name || t('hq.system'))}</b>
                {it.m.user?.role && <span>{t(`roles.${it.m.user.role}`)}</span>}
              </div>
              <p className="ch-text">{it.m.text}</p>
              <small className="ch-time lat">{fmtTime(it.m.sent_at)}</small>
            </div>
          )
        ))}
      </div>

      {d.write_block === null ? (
        <div className="ch-box">
          <textarea
            rows={2}
            maxLength={2000}
            value={text}
            placeholder={t('hq.chat.placeholder')}
            onChange={(e) => setText(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); send() } }}
          />
          <button className="ca-btn ca-main" disabled={busy || !text.trim()} onClick={send}>{t('hq.chat.send')}</button>
          {error && <span className="ca-error">{error}</span>}
        </div>
      ) : (
        <div className="ch-ro">
          {t(`hq.chat.block.${d.write_block}`, { role: d.holder_role ? t(`roles.${d.holder_role}`) : '—' })}
        </div>
      )}
    </section>
  )
}