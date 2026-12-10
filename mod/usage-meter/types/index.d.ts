export type Win = { kind: string; pct: number; resetsAt: string | null }
export type Reading = { t: number; windows: Win[] }

declare module 'claude-code' {
  interface PluginState {
    'usage-meter': { reading: Reading | null; now: number }
  }
}
