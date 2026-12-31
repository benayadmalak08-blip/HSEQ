// الفترة في سجل البلاغات ونافذة التصدير ← تاريخ «من» و«إلى» (حسب تاريخ الحدث)
// all = كل الفترات، month = هذا الشهر، year = هذه السنة، custom = من تاريخ لتاريخ

export const PERIODS = ['all', 'month', 'year', 'custom']

const iso = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`

export function periodRange(period, from, to) {
  const now = new Date()
  if (period === 'month') {
    return { from: iso(new Date(now.getFullYear(), now.getMonth(), 1)), to: iso(new Date(now.getFullYear(), now.getMonth() + 1, 0)) }
  }
  if (period === 'year') return { from: `${now.getFullYear()}-01-01`, to: `${now.getFullYear()}-12-31` }
  if (period === 'custom') return { ...(from && { from }), ...(to && { to }) }
  return {}
}
