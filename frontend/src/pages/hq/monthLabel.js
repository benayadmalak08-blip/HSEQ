// اسم الشهر من «2026-11» ← «نوفمبر 2026» / «November 2026»
export function monthLabel(ym, lang) {
  const [y, m] = String(ym).split('-').map(Number)
  return new Date(y, m - 1, 1).toLocaleDateString(lang === 'ar' ? 'ar-LY' : 'en-GB', { month: 'long', year: 'numeric' })
}