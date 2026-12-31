// رابط العنصر اللي يخص الإشعار (FR-83): البلاغ أو التقرير
// الجودة (التدقيق وعدم المطابقة) ما عندهاش صفحة في الويب للإدارة توا ← بدون رابط
const LINKS = {
  case: (id) => `/cases/${id}`,
  weekly_report: (id) => `/weekly-reports/${id}`,
  monthly_report: (id) => `/monthly-reports/${id}`,
  consolidated_weekly: (id) => `/consolidated-weekly/${id}`,
  consolidated_monthly: (id) => `/consolidated-monthly/${id}`,
  support_request: () => '/admin/support',   // طلب مساعدة ← صفحة الطلبات عند مدير النظام
}

export const notifLink = (n, role) => {
  if (!n?.subject_id) return null
  // منسق الجودة: إشعار التقرير المجمّع يفتح نافذة أنشطة الجودة (القسم 12)
  if (n.subject_type === 'consolidated_weekly' && role === 'QualityCoordinator') return `/?cw=${n.subject_id}`
  return LINKS[n.subject_type] ? LINKS[n.subject_type](n.subject_id) : null
}

// الفئات حسب FR-82
export const CATEGORIES = ['Urgent', 'Returned', 'New']