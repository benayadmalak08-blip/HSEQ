import axios from 'axios'
import i18n from '../i18n'

// عنوان الخادم (Laravel API متاع ملاك).
// غيّريه من ملف .env بالمفتاح VITE_API_URL عند الحاجة.
const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL || 'http://localhost:8000/api',
  headers: { Accept: 'application/json' },
})

// مع كل طلب: التوكن لو المستخدم مسجّل دخول، ولغة الواجهة (X-Lang)
// باش رسائل الخادم وأسماء البنود في التقارير تجي بنفس لغة الشاشة
api.interceptors.request.use((config) => {
  const token = localStorage.getItem('hseq_token')
  if (token) config.headers.Authorization = `Bearer ${token}`
  config.headers['X-Lang'] = i18n.language?.startsWith('en') ? 'en' : 'ar'
  return config
})

export default api