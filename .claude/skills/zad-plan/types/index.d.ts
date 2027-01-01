/** [proof]: the level of proof that closes the row, from the table's fourth cell; empty when the table has none. */
export type PlanRow = { mark: string; title: string; doneWhen: string; proof: string }
export type PlanPart = { title: string; rows: PlanRow[]; body: string }
export type Plan = { parts: PlanPart[]; error: string }
/** What the engine and git say by themselves, never typed by hand. */
export type Live = { helpers: string[]; move: string; written: string }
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
