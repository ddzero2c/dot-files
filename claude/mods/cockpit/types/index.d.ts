/** One rate-limit window: percent used and when it resets. */
export type Win = { used: number; resetsAt?: string }

/** A per-model weekly window the usage endpoint lists (`weekly_scoped`), under the server's label: Fable, Opus, ... */
export type Scoped = { label: string; win: Win }

/** What the usage band shows: the 5h / 7d windows, the per-model weekly windows, the session's cost and its token totals. */
export type Snap = {
  five: Win | null
  seven: Win | null
  scoped: Scoped[]
  usd: number | null
  tokIn: number
  tokOut: number
  tokCache: number
}

declare module 'claude-code' {
  interface PluginState {
    cockpit: {
      snap: Snap
    }
  }
}
