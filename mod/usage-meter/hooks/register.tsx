import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register, SessionRateLimit } from 'claude-code'

import type { Reading, Win } from '../types'

const FOLDER = 'C:/Users/Public/Claude Public/usage-widget'
const STALE_MS = 35 * 60_000
const NAMES: Record<string, string> = { five_hour: '5h', seven_day: 'Wk' }

const reading = atom({ plugin: 'usage-meter', key: 'reading' } as const, null)
const now = atom({ plugin: 'usage-meter', key: 'now' } as const, 0)

const toWindows = (limits: readonly SessionRateLimit[]): Win[] =>
  limits
    .filter(l => l.kind in NAMES)
    .map(l => ({ kind: l.kind, pct: l.percentUsed, resetsAt: l.resetsAt ?? null }))

const left = (ms: number): string => {
  const m = Math.max(0, Math.floor(ms / 60_000))
  const d = Math.floor(m / 1440)
  const h = Math.floor((m % 1440) / 60)

  return d > 0 ? `${d}d ${h}h` : h > 0 ? `${h}h ${m % 60}m` : `${m}m`
}

async function record($: EngineInterface, limits: readonly SessionRateLimit[]) {
  const windows = toWindows(limits)
  if (windows.length === 0) return
  const t = await $.clock.now()
  const next: Reading = { t, windows }
  await update($, reading, () => next)
  await update($, now, () => t)
  // Write beside, then swap in one step, so the widget never reads half a file.
  const tmp = `${FOLDER}/usage.${Math.random().toString(36).slice(2)}.tmp`
  await $.fs.write(tmp, JSON.stringify(next))
  await $.fs.rename(tmp, `${FOLDER}/usage.json`)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const started = await next(e)
    $.clock.every(30_000, () => {
      void $.clock.now().then(t => update($, now, () => t))
    })
    // Empty until a reply has come; after a reload it holds the last reply's.
    const { rateLimits } = await $.session.usage()
    const had = await read($, reading)
    const isSame = JSON.stringify(had?.windows) === JSON.stringify(toWindows(rateLimits))
    if (!isSame) await record($, rateLimits)

    return started
  })

  on('session.measure', async ($, e, next) => {
    await record($, e.rateLimits)

    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const r = await read($, reading)
    if (r === null || e.props.hasSurvey) return next(e)

    const t = Math.max(await read($, now), r.t)
    const isStale = t - r.t > STALE_MS
    const { Box, Text } = $.ui.resolve(e)

    return (
      <Box>
        {r.windows.map((w, i) => {
          const ms = w.resetsAt === null ? null : Date.parse(w.resetsAt) - t
          const hasReset = ms !== null && ms <= 0
          const color = isStale || hasReset ? undefined : w.pct >= 90 ? 'red' : w.pct >= 70 ? 'yellow' : undefined

          return (
            <Text color={color} dimColor={isStale || hasReset} tabular>
              {i > 0 ? '  |  ' : ''}
              {NAMES[w.kind]} {hasReset ? 'just reset' : `${Math.round(w.pct)}%`}
              {ms !== null && !hasReset ? ` · ${left(ms)}` : ''}
            </Text>
          )
        })}
        {isStale && <Text dimColor>  STALE, updated {left(t - r.t)} ago</Text>}
      </Box>
    )
  })
}
