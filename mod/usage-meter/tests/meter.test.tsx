import { expect, mock, test } from 'claude-code/testing'

const NOW = Date.parse('2026-12-10T08:00:00Z')
const IN_2H = '2026-12-10T10:10:00Z'
const BAND = {
  plugin: 'usage-meter',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 10, bodyColumns: 80,
    scroll: { offset: 0, bodyRows: 9 }, view: {},
  },
} as const

const draw = async ($: any, pct: number, now: number, resetsAt = IN_2H, on?: any) => {
  on('state.get', (_: any, e: any) => e.key === 'reading'
    ? { value: { value: { t: NOW, windows: [{ kind: 'five_hour', pct, resetsAt }] }, version: 1 } }
    : { value: { value: now, version: 1 } })
  const ui = await $.ui.mount({ ...BAND, surface: 'desktop' })
  const row = await ui.find({ type: 'Text', text: /5h/ })
  const stale = await ui.find({ type: 'Text', text: /STALE/ })
  await ui.unmount()
  return { text: row?.text, color: row?.props?.color, stale: stale !== undefined }
}

for (const [pct, color] of [[10, undefined], [75, 'yellow'], [95, 'red']] as const) {
  test(`${pct}% draws as ${color ?? 'plain'}`, async ($, on) => {
    const r = await draw($, pct, NOW, IN_2H, on)
    expect(r.text).toBe(`5h ${pct}% · 2h 10m`)
    expect(r.color).toBe(color)
    expect(r.stale).toBe(false)
  })
}
test('36 minutes old is stale and gray', async ($, on) => {
  const r = await draw($, 95, NOW + 36 * 60_000, IN_2H, on)
  expect(r.stale).toBe(true)
  expect(r.color).toBe(undefined)
})
test('past its reset shows no old number', async ($, on) => {
  const r = await draw($, 95, NOW + 60_000, '2026-12-10T08:00:30Z', on)
  expect(r.text).toBe('5h just reset')
})
