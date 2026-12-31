import { useEffect, useRef } from 'react'
import { createPortal } from 'react-dom'
import { useTranslation } from 'react-i18next'
import './ExportLang.css'

// نافذة اختيار لغة الملف قبل التصدير (Word / PDF / Excel)
// العربي: العناوين وأسماء البنود بالعربي ومن اليمين لليسار. الإنجليزي: كما في نماذج الشركة.
// اللي كتبه المستخدمين (الأنشطة، الأوصاف) يطلع كما هو بدون ترجمة.
export default function ExportLangModal({ format, onPick, onClose }) {
  const { t, i18n } = useTranslation()
  const current = i18n.language?.startsWith('en') ? 'en' : 'ar'
  const first = useRef(null)

  useEffect(() => {
    first.current?.focus()
    const esc = (e) => e.key === 'Escape' && onClose()
    window.addEventListener('keydown', esc)
    return () => window.removeEventListener('keydown', esc)
  }, [onClose])

  const langs = current === 'ar' ? ['ar', 'en'] : ['en', 'ar']

  return createPortal(
    <div className="ov-overlay" onClick={onClose}>
      <div className="el-modal" role="dialog" aria-modal="true" aria-labelledby="el-title" onClick={(e) => e.stopPropagation()}>
        <button className="el-x" onClick={onClose} aria-label={t('common.close')}>×</button>
        <span className="el-badge">{format}</span>
        <h3 id="el-title">{t('export_lang.title')}</h3>
        <p className="el-sub">{t('export_lang.sub')}</p>

        <div className="el-opts">
          {langs.map((l, i) => (
            <button key={l} ref={i === 0 ? first : null} className={`el-opt ${l}`} dir={l === 'ar' ? 'rtl' : 'ltr'} onClick={() => onPick(l)}>
              <span className="el-glyph" aria-hidden="true">{l === 'ar' ? 'ع' : 'En'}</span>
              <span className="el-txt">
                <b>{t(`export_lang.${l}`)}</b>
                <small>{t(`export_lang.${l}_hint`)}</small>
              </span>
              {l === current && <span className="el-cur">{t('export_lang.current')}</span>}
            </button>
          ))}
        </div>
      </div>
    </div>,
    document.body,
  )
}