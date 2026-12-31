import { useEffect, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import api from '../services/api'
import QualitySectionModal from './QualitySectionModal'

// لمنسق الجودة بس: لو فيه تقرير أسبوعي مجمّع مفتوح وأنشطة الجودة فاضية ← النافذة تطلع وحدها مرة في الجلسة
// والإشعار يفتحها على تقرير معيّن (?cw=ID)

const KEY = (id) => `hseq_qs_later_${id}`

export default function QualityPrompt() {
  const { search, pathname } = useLocation()
  const navigate = useNavigate()
  const fromLink = new URLSearchParams(search).get('cw')
  const [auto, setAuto] = useState(null)       // رقم التقرير اللي تفتح عليه وحدها

  useEffect(() => {
    api.get('/quality/consolidated-weekly/current').then((r) => {
      const rep = r.data.report
      let later = false
      try { later = sessionStorage.getItem(KEY(rep?.id)) === '1' } catch { /* التخزين مقفول */ }
      if (rep && rep.can_edit && !rep.quality_activities.trim() && !later) setAuto(rep.id)
    }).catch(() => {})
  }, [])

  const open = fromLink || auto
  if (!open) return null

  const close = () => {
    try { sessionStorage.setItem(KEY(open), '1') } catch { /* التخزين مقفول */ }
    setAuto(null)
    if (fromLink) navigate(pathname, { replace: true })
  }

  return <QualitySectionModal key={open} id={fromLink || auto} onClose={close} />
}