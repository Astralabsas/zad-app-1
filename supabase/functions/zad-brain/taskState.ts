// The one place that says how a day-plan part stands. Silence is never «done» and never «not done»: it is «waiting».
export type Answer = "done" | "partial" | "not_yet" | "cant";
export type TaskState = "open" | "waiting" | Answer;

export interface StateRow { status: string; done_at: string | null }

/**
 * [endMs] is when its last task ends (null = unknown); [lastAnswer] is what the person said last, from zad_errand_log.
 * «Did it but did not record it» is also «waiting»: Zad asks, and never calls it not done.
 */
export function taskState(row: StateRow, lastAnswer?: Answer | null, endMs?: number | null, nowMs = Date.now()): TaskState {
  if (row.done_at || lastAnswer === "done") return "done";
  if (row.status === "declined" || lastAnswer === "cant") return "cant";
  if (lastAnswer === "partial" || lastAnswer === "not_yet") return lastAnswer;
  return endMs != null && nowMs >= endMs ? "waiting" : "open";
}
