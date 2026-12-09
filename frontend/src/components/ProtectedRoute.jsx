import { Navigate } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'

// يمنع الوصول للوحة التحكم بدون تسجيل دخول
export default function ProtectedRoute({ children }) {
  const { user } = useAuth()
  const token = localStorage.getItem('hseq_token')
  if (!token || !user) return <Navigate to="/login" replace />
  return children
}
