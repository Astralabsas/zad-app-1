// «اتعلمته»: نتايج آخر سنة (مشاوير، تذكيرات، قرارات دهب/استثمار/ادخار) → أسطر دروس للعقل في كل رد.
// بيستخدم النوى الصافية: handoffOutcome + tally + lessonLine. مفيش جدول جديد.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Done, lessonLine, tally } from "../_shared/outcomeLesson.ts";
import { handoffOutcome } from "../_shared/outcomeOf.ts";

export const MAX_LESSONS = 3;
const DOMAIN_AR: Record<string, string> = { gold: "الدهب", invest: "الاستثمار", save: "الادخار" };
const PLAN_AR: Record<string, string> = { done_all: "اتعملت كلها", done_part: "اتعمل جزء منها", changed: "اتغيّرت ومااتعملتش" };
const RESULT: Record<string, "good" | "bad" | "neutral"> = { gained: "good", lost: "bad", neutral: "neutral" };

export interface HandoffDbRow { handoff_kind: string; status: string; created_at: string; done_at?: string | null }
export interface DecisionDbRow { kind: string | null; result: string | null; decided_at: string; result_at?: string | null; result_value?: number | string | null }

export function learnedLines(handoffs: HandoffDbRow[], decisions: DecisionDbRow[], nowMs: number): string[] {
  const done: Done[] = [];
  for (const h of handoffs) {
    // 'done' without done_at is a day-plan part somebody only agreed to.
    if (h.status === "done" && !h.done_at) continue;
    const d = handoffOutcome({ kind: h.handoff_kind, status: h.status, created_at: h.created_at, updated_at: h.done_at });
    if (d) done.push(d);
  }
  for (const d of decisions) {
    const domain = d.kind ? DOMAIN_AR[d.kind] : undefined;
    const outcome = d.result ? RESULT[d.result] : undefined;
    if (domain && outcome) done.push({ domain, outcome, at: d.result_at ?? d.decided_at });
  }
  // The newest finished plan, in one line, only what its row says: the result and the share that was done.
  const plan = decisions.filter((d) => d.kind === "day_plan" && d.result && d.result_value != null)
    .sort((a, b) => Date.parse(b.result_at ?? b.decided_at) - Date.parse(a.result_at ?? a.decided_at))[0];
  const planLine = plan ? [`آخر خطة يوم خلصت: ${PLAN_AR[plan.result!] ?? "خلصت"} (${Math.round(Number(plan.result_value))}٪ من اللي فيها اتعمل).`] : [];
  return [...planLine, ...tally(done, nowMs).map(lessonLine).filter((l): l is string => !!l)].slice(0, MAX_LESSONS);
}

/** فشل القراية = من غير دروس؛ الرد مايتعطلش. */
export async function loadLearnedLines(sb: SupabaseClient, userId: string, nowMs = Date.now()): Promise<string[]> {
  const since = new Date(nowMs - 365 * 86_400_000).toISOString();
  try {
    const [h, d] = await Promise.all([
      sb.from("zad_agent_handoffs").select("handoff_kind,status,created_at,done_at")
        .or(`from_user_id.eq.${userId},to_user_id.eq.${userId}`).gte("created_at", since).limit(200),
      sb.from("zad_decision_log").select("kind,result,decided_at,result_at,result_value")
        .eq("user_id", userId).not("result", "is", null).gte("decided_at", since).limit(100),
    ]);
    return learnedLines((h.data ?? []) as HandoffDbRow[], (d.data ?? []) as DecisionDbRow[], nowMs);
  } catch {
    return [];
  }
}
