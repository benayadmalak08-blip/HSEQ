import axios from 'axios'

// عنوان الخادم (Laravel API متاع ملاك).
// غيّريه من ملف .env بالمفتاح VITE_API_URL عند الحاجة.
const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL || 'http://localhost:8000/api',
  headers: { Accept: 'application/json' },
})

// إرفاق التوكن تلقائيًا مع كل طلب لو كان المستخدم مسجّل دخول
api.interceptors.request.use((config) => {
  const token = localStorage.getItem('hseq_token')
  if (token) config.headers.Authorization = `Bearer ${token}`
  return config
})

export default api
