export type Row = { status: string; id: string; name: string }
export type Section = { title: string; rows: Row[] }
export type Plan = { now: string; latest: string[]; sections: Section[]; read: boolean; error?: string }
export type Meter = {
  ctxPercent?: number
  ctxTokens?: number
  ctxWindow?: number
  limits: { kind: string; percentUsed: number; resetsAt?: string }[]
}

declare module 'claude-code' {
  interface PluginState {
    'zad-or-plan': { plan: Shaped<Plan>; meter: Shaped<Meter> }
  }
}
