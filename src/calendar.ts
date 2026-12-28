// A day is a calendar label, never an instant. Do not parse it as local midnight.
export function dayKey(now: Date, timeZone?: string) {
  return new Intl.DateTimeFormat('sv-SE', {
    timeZone, year:'numeric', month:'2-digit', day:'2-digit', calendar:'gregory', numberingSystem:'latn'
  }).format(now)
}

export function weekStart(today: string) {
  const day = new Date(today + 'T00:00:00Z')
  day.setUTCDate(day.getUTCDate() - (day.getUTCDay() + 6) % 7)
  return day.toISOString().slice(0, 10)
}
