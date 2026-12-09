import { useTranslation } from 'react-i18next'

export default function LanguageToggle() {
  const { i18n } = useTranslation()
  const isAr = (i18n.language || 'ar').startsWith('ar')
  const next = isAr ? 'en' : 'ar'

  return (
    <button
      className="icon-btn lat"
      onClick={() => i18n.changeLanguage(next)}
      aria-label="change language"
      title={isAr ? 'English' : 'العربية'}
    >
      {isAr ? 'EN' : 'ع'}
    </button>
  )
}
