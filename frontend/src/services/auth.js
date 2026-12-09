import api from './api'

// مطابق لـ AuthController
export async function login(employeeNo, password) {
  const { data } = await api.post('/login', {
    employee_no: employeeNo,
    password,
    device: 'web',
  })
  if (data.token) localStorage.setItem('hseq_token', data.token)
  return data
}

export async function changePassword(currentPassword, newPassword) {
  const { data } = await api.post('/change-password', {
    current_password: currentPassword,
    new_password: newPassword,
    new_password_confirmation: newPassword,
  })
  return data
}

export async function forgotPassword(employeeNo) {
  const { data } = await api.post('/forgot-password', { employee_no: employeeNo })
  return data
}

export async function logout() {
  try {
    await api.post('/logout')
  } catch {
    // نتجاهل خطأ الخادم ونكمّل الخروج محليًا
  }
  localStorage.removeItem('hseq_token')
  localStorage.removeItem('hseq_user')
}