import { expect, test } from 'claude-code/testing'
import { parseUsage } from '../hooks/parse'

const R = '2026-12-10T11:10:00Z'
const say = (windows: unknown, status = 'ok') => JSON.stringify({ plan: { status, windows } })

test('reads both limits and skips per-model ones', () => {
  expect(parseUsage(say([
    { label: '5-hour limit', percentUsed: 56, resetsAt: R },
    { label: 'Weekly · all models', percentUsed: 51, resetsAt: R },
    { label: 'Weekly · Opus', percentUsed: 9, resetsAt: R },
  ]))).toEqual([
    { kind: 'five_hour', pct: 56, resetsAt: R },
    { kind: 'seven_day', pct: 51, resetsAt: R },
  ])
})
test('gives nothing rather than guess', () => {
  expect(parseUsage('oops')).toEqual([])
  expect(parseUsage(say([], 'unavailable'))).toEqual([])
  expect(parseUsage(say([{ label: '5-hour limit', resetsAt: R }]))).toEqual([])
})
