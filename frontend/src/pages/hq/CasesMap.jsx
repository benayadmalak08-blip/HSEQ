import { useEffect, useRef, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate, useSearchParams } from 'react-router-dom'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import api from '../../services/api'
import { PERIODS, periodRange } from './period'
import '../Dashboard.css'
import './Overview.css'
import './Inbox.css'
import './CasesMap.css'

// FR-91: خريطة البلاغات — مواقع البلاغات ملوّنة حسب مستوى الخطورة (صور الخريطة من OpenStreetMap)
// الضغط على نقطة يقرّب لموقعها ويطلّع ملخصها وزر «فتح البلاغ»
// ومن صفحة البلاغ: /map?case=رقمه ← تفتح الخريطة مقرّبة على موقعه

const COLORS = { High: '#d9353d', Medium: '#e8893a', Low: '#4fa06e', none: '#8a8e98' }
const TYPES = ['UA', 'UC', 'NM', 'INC']
const RISKS = ['High', 'Medium', 'Low']
const LIBYA = [29.5, 15.5]

export default function CasesMap() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [params] = useSearchParams()
  const focusId = Number(params.get('case')) || null

  const [site, setSite] = useState('')
  const [type, setType] = useState('')
  const [risk, setRisk] = useState('')
  const [status, setStatus] = useState('')
  const [period, setPeriod] = useState('all')
  const [res, setRes] = useState({ key: null, data: null })

  const boxRef = useRef(null)
  const mapRef = useRef(null)
  const layerRef = useRef(null)
  const navRef = useRef(navigate)
  const tRef = useRef(t)
  const fittedRef = useRef(false)

  useEffect(() => { navRef.current = navigate; tRef.current = t })

  const key = JSON.stringify({
    ...(site && { site }), ...(type && { type }), ...(risk && { risk }), ...(status && { status }), ...periodRange(period),
  })
  const data = res.key === key ? res.data : null
  const shown = res.data || null

  useEffect(() => {
    api.get('/hq/map', { params: JSON.parse(key) })
      .then((r) => setRes({ key, data: r.data }))
      .catch(() => setRes({ key, data: false }))
  }, [key])

  // الخريطة تتعمل مرة وحدة
  useEffect(() => {
    const map = L.map(boxRef.current, { center: LIBYA, zoom: 5, zoomControl: true })
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; OpenStreetMap contributors',
    }).addTo(map)
    layerRef.current = L.layerGroup().addTo(map)
    mapRef.current = map
    return () => { map.remove(); mapRef.current = null }
  }, [])

  // النقاط: تتبدّل مع كل تصفية
  useEffect(() => {
    const map = mapRef.current
    const layer = layerRef.current
    if (!map || !shown) return
    layer.clearLayers()

    const markers = {}
    shown.points.forEach((p) => {
      const color = COLORS[p.risk_level] || COLORS.none
            const m = L.marker([p.lat, p.lng], { icon: pinIcon(p, color, p.id === focusId), riseOnHover: true })
      m.bindPopup(() => popup(p, tRef.current, () => navRef.current(`/cases/${p.id}`)), { minWidth: 220 })
      m.on('click', () => map.flyTo([p.lat, p.lng], Math.max(map.getZoom(), 15), { duration: 0.6 }))
      m.addTo(layer)
      markers[p.id] = m
    })

    // FR-91: جاي من صفحة البلاغ ← نقرّبوا لموقعه ونفتحوا ملخصه
    const focus = focusId && shown.points.find((p) => p.id === focusId)
    if (focus && !fittedRef.current) {
      map.setView([focus.lat, focus.lng], 16)
      markers[focus.id].openPopup()
      fittedRef.current = true
    } else if (shown.points.length > 0 && !fittedRef.current) {
      map.fitBounds(L.latLngBounds(shown.points.map((p) => [p.lat, p.lng])), { padding: [40, 40], maxZoom: 13 })
      fittedRef.current = true
    }
  }, [shown, focusId])

  const change = (setter) => (e) => { setter(e.target.value); fittedRef.current = false }

  return (
    <div className="dash ov">
      <div className="ov-head">
        <div>
          <h1 className="dash-hi">{t('hq.map.title')}</h1>
          <p className="dash-sub">{shown ? t('hq.map.sub', { n: shown.points.length }) : t('hq.loading')}</p>
        </div>
      </div>

      <div className="ib-bar">
        <select className="ib-select" value={site} onChange={change(setSite)} aria-label={t('hq.col.site')}>
          <option value="">{t('hq.all_sites')}</option>
          {(shown?.sites || []).map((s) => <option key={s.code} value={s.code}>{s.name}</option>)}
        </select>
        <select className="ib-select" value={type} onChange={change(setType)} aria-label={t('hq.col.type')}>
          <option value="">{t('hq.map.all_types')}</option>
          {TYPES.map((x) => <option key={x} value={x}>{t(`hq.type.${x}`)}</option>)}
        </select>
        <select className="ib-select" value={status} onChange={change(setStatus)} aria-label={t('hq.col.status')}>
          <option value="">{t('hq.registry.all_status')}</option>
          <option value="open">{t('hq.registry.status.open')}</option>
          <option value="closed">{t('hq.registry.status.closed')}</option>
        </select>
        <select className="ib-select" value={period} onChange={change(setPeriod)} aria-label={t('hq.registry.period')}>
          {PERIODS.filter((p) => p !== 'custom').map((p) => <option key={p} value={p}>{t(`hq.registry.per.${p}`)}</option>)}
        </select>
      </div>

      {/* مفتاح الألوان = تصفية الخطورة */}
      <div className="mp-legend">
        {RISKS.map((r) => (
          <button key={r} className={`mp-key ${risk === r ? 'on' : ''}`} aria-pressed={risk === r}
            onClick={() => { setRisk(risk === r ? '' : r); fittedRef.current = false }}>
            <i style={{ background: COLORS[r] }} />{t(`hq.risk.${r}`)}
            {shown && !risk && <b className="lat">{shown.counts[r]}</b>}
          </button>
        ))}
      </div>

      {data === false && <div className="ov-error">{t('hq.load_error')}</div>}

      <section className={`card mp-card ${data === null && shown ? 'ib-loading' : ''}`}>
        <div ref={boxRef} className="mp-map" dir="ltr" />
        {shown && shown.points.length === 0 && <div className="mp-empty">{t('hq.map.empty')}</div>}
      </section>
    </div>
  )
}
// دبوس البلاغ: لونه حسب الخطورة، وجواه نوع البلاغ، والعالي ينبض
function pinIcon(p, color, focused) {
  const cls = `mp-pin${p.risk_level === 'High' ? ' hot' : ''}${focused ? ' focus' : ''}`
  return L.divIcon({
    className: 'mp-pin-wrap',
    html: `<div class="${cls}" style="--c:${color}"><span>${p.type}</span></div>`,
    iconSize: [40, 48],
    iconAnchor: [20, 46],
    popupAnchor: [0, -44],
  })
}
// ملخص النقطة: يتبني بـ DOM (مش HTML نصي) باش أي نص يتعرض كما هو
function popup(p, t, open) {
  const box = document.createElement('div')
  box.className = 'mp-pop'
  box.dir = document.documentElement.dir || 'rtl'
  const line = (cls, text) => {
    const el = document.createElement('div')
    el.className = cls
    el.textContent = text
    box.appendChild(el)
  }
  line('mp-ref', p.reference_no || '—')
  line('mp-title', p.title || '—')
  line('mp-meta', `${t(`hq.type.${p.type}`)} · ${p.site} · ${p.event_date.split('-').reverse().join('/')}`)
  line('mp-meta', `${t('hq.col.risk')}: ${p.risk_level ? `${t(`hq.risk.${p.risk_level}`)} (${p.risk_score})` : '—'} · ${t(`hq.stage.${p.stage}`)}`)
  const btn = document.createElement('button')
  btn.className = 'mp-open'
  btn.textContent = t('hq.map.open_case')
  btn.addEventListener('click', open)
  box.appendChild(btn)
  return box
}
