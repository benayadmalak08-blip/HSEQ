import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const fmtTime = (d) => (d ? `${fmt(d)} ${String(d).slice(11, 16)}` : '—')

// ===== المسار (FR-38) =====
export default function ReportPath({ type, id, path, url }) {
  const { t } = useTranslation()
  const [res, setRes] = useState(null)
  useEffect(() => {
    api.get(url || `/hq/threads/${type}/${id}/path`).then((x) => setRes(x.data)).catch(() => setRes(false))
  }, [type, id, url])

  if (res === null) return <div className="ov-muted">{t('hq.loading')}</div>
  if (res === false) return <div className="ov-error">{t('hq.load_error')}</div>

  const items = [...res.items].reverse()
  return (
    <section className="card">
      {res.holder_role && (
        <p className="cp-holder">{t('hq.now_with')}: <b>{t(`roles.${res.holder_role}`)}</b> · {t(`hq.stage.${res.stage}`)}</p>
      )}
      {items.length === 0 ? <div className="ov-empty">{t('hq.none')}</div> : (
        <ol className="cp-timeline">
          {items.map((s, i) => {
            const back = s.from_stage && path.indexOf(s.to_stage) < path.indexOf(s.from_stage)
            return (
              <li key={i} className={back ? 'back' : ''}>
                <div className="cp-tl-h">
                  <b>{s.from_stage ? `${t(`hq.stage.${s.from_stage}`)} ${t('hq.arrow')} ${t(`hq.stage.${s.to_stage}`)}` : t(`hq.stage.${s.to_stage}`)}</b>
                  <span className="lat">{fmtTime(s.at)}</span>
                </div>
                <div className="cp-tl-who">{s.user ? `${s.user.name} — ${t(`roles.${s.user.role}`)}` : t('hq.system')}</div>
                {s.note && <div className="cp-tl-note">{s.note}</div>}
              </li>
            )
          })}
        </ol>
      )}
    </section>
  )
}