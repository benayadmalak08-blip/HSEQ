import i18n from 'i18next'
import { initReactI18next } from 'react-i18next'
import LanguageDetector from 'i18next-browser-languagedetector'
import ar from './locales/ar.json'
import en from './locales/en.json'

i18n
  .use(LanguageDetector)
  .use(initReactI18next)
  .init({
    resources: {
      ar: { translation: ar },
      en: { translation: en },
    },
    fallbackLng: 'ar',
    supportedLngs: ['ar', 'en'],
    load: 'languageOnly',
    detection: { order: ['localStorage', 'navigator'], caches: ['localStorage'] },
    interpolation: { escapeValue: false },
  })

// ضبط اتجاه الصفحة (RTL / LTR) حسب اللغة
const applyDir = (lng) => {
  const code = lng && lng.startsWith('en') ? 'en' : 'ar'
  const dir = code === 'ar' ? 'rtl' : 'ltr'
  document.documentElement.setAttribute('lang', code)
  document.documentElement.setAttribute('dir', dir)
}

applyDir(i18n.language)
i18n.on('languageChanged', applyDir)

export default i18n
