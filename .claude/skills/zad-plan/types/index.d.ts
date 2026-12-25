export type PlanRow = { mark: string; title: string; doneWhen: string }
export type PlanPart = { title: string; rows: PlanRow[]; body: string }
export type Plan = { parts: PlanPart[]; error: string }
/** One job under way: its steps done, and the step it is on. */
export type Job = { title: string; done: number; total: number; next: string }
/** What the engine and git say by themselves, never typed by hand. */
export type Live = { helpers: string[]; jobs: Job[]; move: string; written: string }
/** What GitHub says, by pull request number; the emulator's last run under EMULATOR. */
export type States = Record<string, string>

declare module 'claude-code' {
  interface PluginState {
    'zad-plan': {
      plan: Shaped<Plan>
      tab: Shaped<string>
      live: Shaped<Live>
      states: Shaped<States>
    }
  }
}
