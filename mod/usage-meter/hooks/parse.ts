import type { Win } from '../types'

// What the Claude app's usage readout says, as the windows the widget shows.
// Empty when it has no numbers: never a guess.
export const parseUsage = (text: string): Win[] => {
  let plan: any
  try {
    plan = JSON.parse(text)?.plan
  } catch {
    return []
  }
  if (plan?.status !== 'ok' || !Array.isArray(plan.windows)) return []

  return plan.windows.flatMap((w: any): Win[] => {
    const label = String(w?.label)
    const kind = label.startsWith('5-hour') ? 'five_hour' : /^Weekly.*all models/.test(label) ? 'seven_day' : null
    if (kind === null || typeof w.percentUsed !== 'number') return []

    return [{ kind, pct: w.percentUsed, resetsAt: w.resetsAt ?? null }]
  })
}
