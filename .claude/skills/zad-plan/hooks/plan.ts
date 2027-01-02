import type { Plan, PlanPart } from '../types'

const MARKS = ['✅', '🟢', '🟡', '⬜', '⛔']

/**
 * Each `## ` part of the plan: its status rows, and its text as written. A fourth cell, when the table has one, is the
 * level of proof that closes the row («الدليل»: وهمي، CI، محاكي، إنتاج، عيلة).
 */
export function parsePlan(text: string): Plan {
  const parts = text
    .split(/^## /m)
    .slice(1)
    .map(part => {
      const [title = '', ...lines] = part.split('\n')
      const rows = lines
        .map(line => line.split('|').map(cell => cell.trim()))
        .filter(cells => MARKS.includes(cells[1] ?? ''))
        .map(([, mark = '', name = '', doneWhen = '', proof = '']) => ({
          mark,
          title: name,
          doneWhen: doneWhen.replace(/<br\s*\/?>/g, '\n'),
          proof,
        }))
      return { title: title.trim(), rows, body: lines.join('\n').trim() }
    })

  return { parts, error: '' }
}

export const TEAM = 'الفريق'
export const DONE_PART = 'اللي خلص'

/** Where a part sits in the pane: a numbered step of the plan, the team, what is done, work on the side, or text. */
export function shelfOf({ title, rows }: PlanPart): 'step' | 'team' | 'done' | 'side' | 'text' {
  if (rows.length === 0) return 'text'
  if (title === TEAM) return 'team'
  if (title === DONE_PART) return 'done'

  return /^[٠-٩0-9]/.test(title) ? 'step' : 'side'
}

const digits = (value: number) =>
  String(value).replace(/\d/g, digit => '٠١٢٣٤٥٦٧٨٩'[Number(digit)] ?? digit)

/** «من ٤ دقايق», from two times in milliseconds. */
export function ago(then: number, now: number): string {
  const minutes = Math.max(0, Math.round((now - then) / 60_000))
  if (minutes < 1) return 'دلوقتي'
  if (minutes < 60) return `من ${digits(minutes)} دقيقة`
  const hours = Math.round(minutes / 60)

  return hours < 24
    ? `من ${digits(hours)} ساعة`
    : `من ${digits(Math.round(hours / 24))} يوم`
}

type Check = { __typename: string; status?: string; conclusion?: string }
export type Pull = { number: number; state: string; statusCheckRollup: Check[] }
export type Run = { status: string; conclusion: string; createdAt: string }

export const DELIVERED = 'اتدمج'

/** What GitHub says of a pull request: delivered, or how its checks stand. */
export function pullLine({ state, statusCheckRollup }: Pull): string {
  if (state === 'MERGED') return DELIVERED
  if (state === 'CLOSED') return 'اتقفل'
  // The Vercel preview is not a check of ours and is always red.
  const runs = statusCheckRollup.filter(check => check.__typename === 'CheckRun')
  const failed = runs.filter(run => run.conclusion === 'FAILURE').length
  const waiting = runs.filter(run => run.status !== 'COMPLETED').length
  if (failed > 0) return `الفحوص: ${digits(failed)} وقع`
  if (waiting > 0) return `الفحوص شغالة، باقي ${digits(waiting)}`

  return runs.length > 0 ? 'الفحوص كلها عدّت، ومستني الدمج' : 'مستني الفحوص'
}

export const MERGED = 'merged'

/** What went in since this time yesterday. It moves with every merge, whether or not the plan file was touched. */
export function mergedLine(merged: { mergedAt: string }[], now: number): string {
  const count = merged.filter(({ mergedAt }) => now - Date.parse(mergedAt) < 86_400_000).length

  return count > 0 ? `اتدمج في آخر ٢٤ ساعة: ${digits(count)}` : ''
}

/** The emulator's last run, as GitHub reports it. */
export function runLine({ status, conclusion, createdAt }: Run, now: number): string {
  const since = ago(Date.parse(createdAt), now)
  if (status !== 'completed') return `شغال، بدأ ${since}`

  return conclusion === 'success'
    ? `آخر لفة نجحت، بدأت ${since}`
    : `آخر لفة وقفت عند مشكلة، بدأت ${since}`
}

export const EMULATOR = 'emulator'

/** The live line of a row: by the pull request it names, or the emulator's own. */
export function stateKey(title: string): string {
  return /#(\d+)/.exec(title)?.[1] ?? (title.startsWith('المحاكي') ? EMULATOR : '')
}
