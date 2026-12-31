import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../../services/api'
import ExportLangModal from '../../components/ExportLangModal'

// ===== UC-18 / FR-53: التصدير بصيغتي Word و PDF من الباك =====
// قبل التصدير تطلع نافذة تختار فيها لغة الملف (عربي من اليمين لليسار، أو إنجليزي)
export default function ExportButtons({ type, id, refNo, endpoint }) {
  const { t } = useTranslation()
  const [busy, setBusy] = useState(null)
  const [pick, setPick] = useState(null)   // الصيغة اللي تنتظر اختيار اللغة
  const [error, setError] = useState('')

  const download = async (format, lang) => {
    setBusy(format)
    setError('')
    try {
      const x = await api.get(endpoint || `/hq/reports/${type}/${id}/export`, { params: { format, lang }, responseType: 'blob' })
      const url = URL.createObjectURL(x.data)
      const a = document.createElement('a')
      a.href = url
      a.download = `${refNo}.${format}`
      document.body.appendChild(a)
      a.click()
      a.remove()
      URL.revokeObjectURL(url)
    } catch (e) {
      // 2أ: تعذّر PDF ← الرسالة تقترح Word
      let msg = t('hq.load_error')
      try { msg = JSON.parse(await e.response.data.text()).message || msg } catch { /* يقعد الافتراضي */ }
      setError(msg)
    } finally {
      setBusy(null)
    }
  }

  return (
    <>
      <button className="ca-btn" disabled={busy !== null} onClick={() => setPick('docx')}>
        {busy === 'docx' ? t('hq.registry.exporting') : t('hq.wk.export_word')}
      </button>
      <button className="ca-btn" disabled={busy !== null} onClick={() => setPick('pdf')}>
        {busy === 'pdf' ? t('hq.registry.exporting') : t('hq.wk.export_pdf')}
      </button>
      {error && <span className="ca-error wk-exp-err">{error}</span>}

      {pick && (
        <ExportLangModal
          format={pick === 'pdf' ? 'PDF' : 'Word'}
          onClose={() => setPick(null)}
          onPick={(lang) => { const f = pick; setPick(null); download(f, lang) }}
        />
      )}
    </>
  )
}