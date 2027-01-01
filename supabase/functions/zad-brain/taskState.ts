// The one place that says how a day-plan part stands. Silence is never «done» and never «not done»: it is «waiting».
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
export type Answer = "done" | "partial" | "not_yet" | "cant";
export type TaskState = "open" | "waiting" | Answer;

export interface StateRow { status: string; done_at: string | null; said?: Answer | null }

/**
 * [endMs] is when its last task ends (null = unknown); [lastAnswer] is what the person said last, from zad_errand_log.
 * «Did it but did not record it» is also «waiting»: Zad asks, and never calls it not done.
 */
export function taskState(row: StateRow, lastAnswer: Answer | null | undefined = row.said, endMs?: number | null, nowMs = Date.now()): TaskState {
  if (row.done_at || lastAnswer === "done") return "done";
  if (row.status === "declined" || lastAnswer === "cant") return "cant";
  if (lastAnswer === "partial" || lastAnswer === "not_yet") return lastAnswer;
  return endMs != null && nowMs >= endMs ? "waiting" : "open";
}

/** The newest «said:<answer>» per handoff, from zad_errand_log (written by zad_day_plan_answer_service). One read; a failed read = no answers, so silence stays «waiting». */
export async function lastAnswers(sb: SupabaseClient, ids: readonly string[]): Promise<Map<string, Answer>> {
  const out = new Map<string, Answer>();
  if (!ids.length) return out;
  const { data, error } = await sb.from("zad_errand_log").select("handoff_id,to_status").in("handoff_id", [...ids]).like("to_status", "said:%").order("id", { ascending: false }).limit(500);
  if (error) return out;
  for (const r of (data ?? []) as Array<{ handoff_id: string; to_status: string }>) {
    const a = r.to_status.slice(5).split(" ")[0];
    if ((a === "partial" || a === "not_yet") && !out.has(r.handoff_id)) out.set(r.handoff_id, a);
  }
  return out;
}
