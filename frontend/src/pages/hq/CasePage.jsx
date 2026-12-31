import { useEffect, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import { RiskBadge, StageBadge } from './Overview'
import CaseActions from './CaseActions'
import CaseChat from './CaseChat'
import ActionsTab from './ActionsTab'
import '../Dashboard.css'
import './Overview.css'
import './CasePage.css'

// UC-40 / FR-32: صفحة البلاغ لأدوار الإدارة — للقراءة فقط
// تبويبات: البيانات، والإجراءات، والتحقيق (للحوادث)، والمسار، وسجل التعديلات

// مراحل المسار كاملة (مؤشر المسار في SRS 3.1)
const PATH = ['SiteReview', 'HQReview', 'HQConfirm', 'MonitorApproval', 'ManagerApproval', 'InExecution', 'Closed']

const fmt = (d) => (d ? String(d).slice(0, 10).split('-').reverse().join('/') : '—')
const fmtTime = (d) => (d ? `${fmt(d)} ${String(d).slice(11, 16)}` : '—')

// عنوان الصور: نفس خادم الـ API بدون /api
const storageUrl = (p) => {
  if (!p || p.startsWith('http')) return p
  const base = (api.defaults.baseURL || '').replace(/\/api\/?$/, '')
  return `${base}/storage/${p}`
}

// سطر «الاسم: القيمة» — لا يظهر لو القيمة فارغة
function Row({ label, value }) {
  if (value === null || value === undefined || value === '') return null
  return (
    <div className="cp-row">
      <dt>{label}</dt>
      <dd>{value}</dd>
    </div>
  )
}

function Section({ title, children }) {
  return (
    <section className="card cp-sec">
      <h2 className="card-h">{title}</h2>
      <dl className="cp-dl">{children}</dl>
    </section>
  )
}

export default function CasePage() {
  const { id } = useParams()
  const navigate = useNavigate()
  const { t } = useTranslation()
  const [res, setRes] = useState({ id: null, data: null })
  const [ver, setVer] = useState(0)   // يزيد بعد الاستلام ← يعيد تحميل البلاغ
  const [tab, setTab] = useState('data')

  const c = res.id === id ? res.data : null   // null = يحمّل، false = خطأ أو غير موجود

  useEffect(() => {
    api.get(`/hq/cases/${id}`)
      .then((r) => setRes({ id, data: r.data }))
      .catch(() => setRes({ id, data: false }))
  }, [id, ver])

  if (c === null) return <div className="dash ov"><div className="ov-muted">{t('hq.loading')}</div></div>
  if (c === false) {
    return (
      <div className="dash ov">
        <button className="cp-back" onClick={() => navigate(-1)}>{t('hq.back')}</button>
        <div className="ov-error">{t('hq.case_not_found')}</div>
      </div>
    )
  }

  const isInc = c.type === 'INC'
  const tabs = [
    { key: 'data', label: t('hq.tab.data') },
    { key: 'actions', label: `${t('hq.tab.actions')} (${c.actions.length})` },
    ...(isInc ? [{ key: 'investigation', label: t('hq.tab.investigation') }] : []),
    { key: 'path', label: t('hq.tab.path') },
    { key: 'chat', label: t('hq.tab.chat') },
    { key: 'edits', label: `${t('hq.tab.edits')} (${c.edits.length})` },
  ]
  const at = PATH.indexOf(c.stage)

  return (
    <div className="dash ov cp">
      <button className="cp-back" onClick={() => navigate(-1)}>{t('hq.back')}</button>

      {/* الرأس: الرقم والنوع والمرحلة والخطورة */}
      <header className="cp-head">
        <div>
          <h1 className="dash-hi lat">{c.reference_no}</h1>
          <p className="dash-sub">
            <b className="cp-type lat">{c.type}</b> {t(`hq.type.${c.type}`)} · {c.site}
            {c.created_by && <> · {t('hq.recorded_by')} {c.created_by}</>}
            {c.is_imported && <> · <span className="ov-wk">{t('hq.imported')}</span></>}
          </p>
        </div>
        <div className="cp-badges">
          <StageBadge stage={c.stage} />
          <RiskBadge level={c.risk_level} score={c.risk_score} />
        </div>
      </header>

      {/* مؤشر المسار: المرحلة الحالية ضمن المراحل كاملة */}
      <ol className="cp-steps" aria-label={t('hq.tab.path')}>
        {PATH.map((s, i) => (
          <li key={s} className={i < at ? 'done' : i === at ? 'now' : ''}>
            <span className="cp-dot lat">{i < at ? '✓' : i + 1}</span>
            <span className="cp-step-txt">{t(`hq.stage.${s}`)}</span>
          </li>
        ))}
      </ol>

      {c.return_reason && (
        <div className="cp-returned">
          <b>{t('hq.returned')}</b> — {c.return_reason}
        </div>
      )}
      {c.claimed_by && <p className="ov-muted cp-claim">{t('hq.claimed_by')}: {c.claimed_by.name}</p>}

      <CaseActions c={c} onClaimed={() => setVer((v) => v + 1)} />

      <div className="cp-tabs" role="tablist">
        {tabs.map((x) => (
          <button key={x.key} role="tab" aria-selected={tab === x.key} className={tab === x.key ? 'on' : ''} onClick={() => setTab(x.key)}>
            {x.label}
          </button>
        ))}
      </div>

      {tab === 'data' && <DataTab c={c} />}
      {tab === 'actions' && <ActionsTab actions={c.actions} caseStage={c.stage} onChanged={() => setVer((v) => v + 1)} />}
      {tab === 'investigation' && isInc && <InvestigationTab inc={c.incident} />}
      {tab === 'path' && <PathTab key={ver} id={c.id} />}
      {tab === 'chat' && <CaseChat id={c.id} />}
      {tab === 'edits' && <EditsTab edits={c.edits} />}
    </div>
  )
}

// ===== البيانات =====
function DataTab({ c }) {
  const { t } = useTranslation()
  const hasMap = c.latitude !== null && c.longitude !== null
  return (
    <div className="cp-grid">
      <Section title={t('hq.sec.event')}>
        <Row label={t('hq.f.domain')} value={c.domain && t(`hq.domain.${c.domain}`)} />
        <Row label={t('hq.f.event_date')} value={`${fmt(c.event_date)}${c.event_time ? ` — ${c.event_time}` : ''}`} />
        <Row label={t('hq.f.event_site')} value={c.event_site} />
        <Row label={t('hq.f.location')} value={c.location} />
        <Row label={t('hq.f.event_department')} value={c.event_department} />
        <Row label={t('hq.f.equipment')} value={c.equipment} />
        <Row label={t('hq.f.activity')} value={c.activity} />
        <Row label={t('hq.f.contractor')} value={c.contractor_name} />
      </Section>

      <Section title={t('hq.sec.details')}>
        <Row label={t('hq.f.title')} value={c.title} />
        <Row label={t('hq.f.description')} value={c.description} />
        <Row label={t('hq.f.potential_outcome')} value={c.potential_outcome} />
        <Row label={t('hq.f.immediate_action')} value={c.immediate_action} />
      </Section>

      <Section title={t('hq.sec.classification')}>
        <Row label={t('hq.f.golden_rule')} value={c.golden_rule} />
        <Row label={t('hq.f.concerned_department')} value={c.concerned_department} />
        <Row label={t('hq.f.likelihood')} value={c.likelihood} />
        <Row label={t('hq.f.severity')} value={c.severity} />
        <Row label={t('hq.col.risk')} value={c.risk_level && <RiskBadge level={c.risk_level} score={c.risk_score} />} />
      </Section>

      {/* الموقع على الخريطة + زر «فتح على الخريطة» */}
      <Section title={t('hq.sec.map')}>
        {hasMap ? (
          <>
            <Row label={t('hq.f.coords')} value={<span className="lat">{c.latitude}, {c.longitude}</span>} />
            {/* FR-91: من صفحة البلاغ إلى موقعه على خريطة النظام */}
            <Link className="cp-map-btn" to={`/map?case=${c.id}`}>{t('hq.open_map')}</Link>
            <a className="cp-map-ext" target="_blank" rel="noreferrer"
              href={`https://www.google.com/maps?q=${c.latitude},${c.longitude}`}>
              {t('hq.map.google')}
            </a>
          </>
        ) : <div className="ov-muted">{t('hq.no_coords')}</div>}
      </Section>

      <section className="card cp-sec cp-wide">
        <h2 className="card-h">{t('hq.sec.photos')} ({c.photos.length})</h2>
        {c.photos.length === 0 ? <div className="ov-muted">{t('hq.no_photos')}</div> : (
          <div className="cp-photos">
            {c.photos.map((p) => (
              <a key={p} href={storageUrl(p)} target="_blank" rel="noreferrer">
                <img src={storageUrl(p)} alt="" loading="lazy" />
              </a>
            ))}
          </div>
        )}
      </section>
    </div>
  )
}

// ===== التحقيق (الحادث) =====
function InvestigationTab({ inc }) {
  const { t } = useTranslation()
  if (!inc) return <section className="card"><div className="ov-empty">{t('hq.no_investigation')}</div></section>
  const yesNo = (v) => (v ? t('hq.yes') : t('hq.no'))
  return (
    <div className="cp-grid">
      <Section title={t('hq.sec.incident')}>
        <Row label={t('hq.f.incident_type')} value={inc.incident_type} />
        <Row label={t('hq.f.qty_bbl')} value={inc.estimated_qty_bbl} />
        <Row label={t('hq.f.spilled')} value={inc.spilled_material} />
        <Row label={t('hq.f.gas_qty')} value={inc.gas_qty_mmscf} />
      </Section>
      <Section title={t('hq.sec.harm')}>
        <Row label={t('hq.f.harm_type')} value={inc.harm_type} />
        <Row label={t('hq.f.injured_category')} value={inc.injured_category} />
        <Row label={t('hq.f.grade')} value={inc.grade_or_class} />
        <Row label={t('hq.f.injury_kind')} value={inc.injury_kind} />
        <Row label={t('hq.f.lost_days')} value={inc.lost_days} />
      </Section>
      <Section title={t('hq.sec.shutdown')}>
        <Row label={t('hq.f.caused_shutdown')} value={yesNo(inc.caused_shutdown)} />
        <Row label={t('hq.f.shutdown_type')} value={inc.shutdown_type} />
        <Row label={t('hq.f.shutdown_hours')} value={inc.shutdown_hours} />
      </Section>
      <Section title={t('hq.sec.cause')}>
        <Row label={t('hq.f.function')} value={inc.function} />
        <Row label={t('hq.f.immediate_cause')} value={inc.immediate_cause} />
        <Row label={t('hq.f.cause_explanation')} value={inc.cause_explanation} />
      </Section>
    </div>
  )
}

// ===== المسار =====
function PathTab({ id }) {
  const { t } = useTranslation()
  const [res, setRes] = useState(null)
  useEffect(() => {
    api.get(`/hq/threads/case/${id}/path`).then((r) => setRes(r.data)).catch(() => setRes(false))
  }, [id])

  if (res === null) return <div className="ov-muted">{t('hq.loading')}</div>
  if (res === false) return <div className="ov-error">{t('hq.load_error')}</div>

  const items = [...res.items].reverse()   // الأحدث فوق
  return (
    <section className="card">
      {res.holder_role && (
        <p className="cp-holder">{t('hq.now_with')}: <b>{t(`roles.${res.holder_role}`)}</b> · {t(`hq.stage.${res.stage}`)}</p>
      )}
      {items.length === 0 ? <div className="ov-empty">{t('hq.none')}</div> : (
        <ol className="cp-timeline">
          {items.map((s, i) => {
            const back = s.from_stage && PATH.indexOf(s.to_stage) < PATH.indexOf(s.from_stage) && s.to_stage !== 'Closed'
            return (
              <li key={i} className={back ? 'back' : ''}>
                <div className="cp-tl-h">
                  <b>{s.from_stage ? `${t(`hq.stage.${s.from_stage}`)} ${t('hq.arrow')} ${t(`hq.stage.${s.to_stage}`)}` : t(`hq.stage.${s.to_stage}`)}</b>
                  <span className="lat">{fmtTime(s.at)}</span>
                </div>
                <div className="cp-tl-who">
                  {s.user ? `${s.user.name} — ${t(`roles.${s.user.role}`)}` : t('hq.system')}
                </div>
                {s.note && <div className="cp-tl-note">{s.note}</div>}
              </li>
            )
          })}
        </ol>
      )}
    </section>
  )
}

// ===== سجل التعديلات (FR-28) =====
function EditsTab({ edits }) {
  const { t } = useTranslation()
  if (edits.length === 0) return <section className="card"><div className="ov-empty">{t('hq.no_edits')}</div></section>
  return (
    <section className="card cp-table-card">
      <div className="ov-table-wrap">
        <table className="ov-table">
          <thead><tr>
            <th>{t('hq.col.field')}</th><th>{t('hq.col.old')}</th><th>{t('hq.col.new')}</th>
            <th>{t('hq.col.by')}</th><th>{t('hq.col.when')}</th>
          </tr></thead>
          <tbody>
            {edits.map((e) => (
              <tr key={e.id}>
                <td>{t(`hq.f.${e.field}`, { defaultValue: e.field })}</td>
                <td className="cp-wrap cp-old">{e.old_value ?? '—'}</td>
                <td className="cp-wrap">{e.new_value ?? '—'}</td>
                <td>{e.user}{e.role && <small className="ov-muted"> — {t(`roles.${e.role}`)}</small>}</td>
                <td className="lat">{fmtTime(e.edited_at)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  )
}
