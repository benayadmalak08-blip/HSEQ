import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../context/AuthContext'
import '../Dashboard.css'
import '../hq/Overview.css'
import './Account.css'
import './Password.css'
import PasswordModal from './PasswordModal'
import EmailModal from './EmailModal'

// الإعدادات: بطاقة المستخدم (للقراءة فقط) + لغة الواجهة
// تغيير كلمة المرور: إجباري في أول دخول، وبعدها من هنا بعد إدخال الحالية (نافذة)
// تغيير البريد: الموظف بنفسه، برمز يوصل للبريد الجديد (نافذة)

const ICONS = {
  id: <><rect x="3.5" y="5" width="17" height="14" rx="2.5" /><circle cx="9" cy="11" r="2.2" /><path d="M5.8 16c.6-1.6 1.8-2.4 3.2-2.4s2.6.8 3.2 2.4M14.5 10h3.5M14.5 13.5h2.5" /></>,
  mail: <><rect x="3.5" y="5.5" width="17" height="13" rx="2.5" /><path d="M4 7l8 6 8-6" /></>,
}

function Ic({ name }) {
  return (
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {ICONS[name]}
    </svg>
  )
}

export default function Settings() {
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [pwOpen, setPwOpen] = useState(false)
  const [mailOpen, setMailOpen] = useState(false)
  const isAr = (i18n.language || 'ar').startsWith('ar')
  const place = user?.site_code || t('settings.hq')
  const role = user?.role ? t(`roles.${user.role}`) : '—'

  const tiles = [
    { icon: 'id', label: t('settings.employee_no'), value: user?.employee_no, ltr: true },
    { icon: 'mail', label: t('settings.email'), value: user?.email, ltr: true },
  ]

  return (
    <div className="dash ov se-page">
      <div className="ov-head">
        <div><h1 className="dash-hi">{t('settings.title')}</h1></div>
      </div>

      {/* بطاقة المستخدم */}
      <section className="card se-hero">
        <div className="se-av">{(user?.name || '?').trim().charAt(0)}</div>
        <div className="se-who">
          <h2>{user?.name || '—'}</h2>
          <div className="se-tags">
            <span className="se-tag gold">{role}</span>
            <span className="se-tag">{place}</span>
          </div>
        </div>
      </section>

      <div className="se-tiles">
        {tiles.map((x) => (
          <div key={x.icon} className="card se-tile">
            <span className="se-ic"><Ic name={x.icon} /></span>
            <span className="se-tl">{x.label}</span>
            <span className={`se-tv ${x.ltr ? 'lat' : ''}`}>{x.value || '—'}</span>
          </div>
        ))}
      </div>

      {/* لغة الواجهة */}
      <section className="card se-row">
        <div>
          <b>{t('settings.lang')}</b>
          <small>{t('settings.lang_hint')}</small>
        </div>
        <div className="se-seg" role="group" aria-label={t('settings.lang')}>
          <button className={isAr ? 'on' : ''} onClick={() => i18n.changeLanguage('ar')}>العربية</button>
          <button className={!isAr ? 'on' : ''} onClick={() => i18n.changeLanguage('en')}>English</button>
        </div>
      </section>

      {/* الأمان: كلمة المرور */}
      <section className="card se-row">
        <div className="se-row-main">
          <span className="se-sec-ic">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
              <rect x="5" y="10.5" width="14" height="10" rx="2.5" /><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3" />
            </svg>
          </span>
          <div>
            <b>{t('settings.password')}</b>
            <small>{t('settings.pw_hint')}</small>
          </div>
        </div>
        <button className="ca-btn" onClick={() => setPwOpen(true)}>{t('settings.pw_btn')}</button>
      </section>

      {/* الأمان: البريد الإلكتروني (الموظف يغيّره بنفسه برمز يوصل للبريد الجديد) */}
      <section className="card se-row">
        <div className="se-row-main">
          <span className="se-sec-ic"><Ic name="mail" /></span>
          <div>
            <b>{t('settings.email')}</b>
            <small>{t('settings.email_row_hint')}</small>
          </div>
        </div>
        <button className="ca-btn" onClick={() => setMailOpen(true)}>{t('settings.email_btn')}</button>
      </section>

      <p className="se-hint">{t('settings.profile_hint')}</p>

      {pwOpen && <PasswordModal onClose={() => setPwOpen(false)} />}
      {mailOpen && <EmailModal onClose={() => setMailOpen(false)} />}
    </div>
  )
}