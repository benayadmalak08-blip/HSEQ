import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { logout } from '../services/auth'
import { useAuth } from '../context/AuthContext'
import ConfirmModal from './ConfirmModal'

export default function LogoutButton({ className = 'icon-btn', style }) {
  const [open, setOpen] = useState(false)
  const [loading, setLoading] = useState(false)
  const navigate = useNavigate()
  const { setUser } = useAuth()
  const { t } = useTranslation()

  async function handleLogout() {
    setLoading(true)
    await logout()
    setUser(null)
    navigate('/login', { replace: true })
  }

  return (
    <>
      <button className={className} style={style} onClick={() => setOpen(true)}>
        {t('dashboard.logout')}
      </button>
      <ConfirmModal
        open={open}
        title="تسجيل الخروج"
        message="هل تريد تسجيل الخروج من النظام؟"
        confirmText={loading ? '...' : 'خروج'}
        cancelText="إلغاء"
        danger
        onConfirm={handleLogout}
        onCancel={() => setOpen(false)}
      />
    </>
  )
}