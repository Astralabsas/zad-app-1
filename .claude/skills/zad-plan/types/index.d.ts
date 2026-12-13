export type Row = { status: string; id: string; name: string }
export type Section = { title: string; rows: Row[] }
export type Plan = {
  source: string
  handoff: string
  order: string
  resume: string[]
  sections: Section[]
  read: boolean
  error?: string
}
export type Meter = {
  ctxPercent?: number
  limits: { kind: string; percentUsed: number; resetsAt?: string }[]
}

declare module 'claude-code' {
  interface PluginState {
    'zad-plan': { plan: Shaped<Plan>; meter: Shaped<Meter> }
  }
}
