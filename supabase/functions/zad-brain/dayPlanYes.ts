// «موافقة، ابعتلهم» after a day plan: the plan turn keeps {day, plan_key, said} on its chat run, and the yes applies it before the model.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type DayHandoffPort, execFamilyDay, supabaseDayPort } from "./familyDayTool.ts";
import type { Act } from "./familyDayMine.ts";
import { isExplicitApproval } from "./memberGoalWiring.ts";
import { customerLine } from "./receipts.ts";
import type { SharedTurn } from "./sharedConversation.ts";
import type { RunContext } from "./validators.ts";

const FRESH_MS = 30 * 60_000;
const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
/** A yes that changes something or asks something is not a yes to the plan as shown. */
const CHANGES = /[?؟]|(?:^|[\s،,.])(?:بس|لكن|إلا|الا)(?=$|[\s،,.])/;

/** The customer's message that the last reply answered: the stored plan counts only if that was the plan turn. */
export function askedBeforeReply(history: readonly SharedTurn[]): string {
  const reply = history.findLastIndex((t) => t?.role === "assistant");
  return String(history.slice(0, Math.max(reply, 0)).findLast((t) => t?.role === "user")?.text ?? "").trim();
}

/** The reply when the stored plan was applied; null leaves the message to the model (no plan, another offer since, a changed plan). */
export async function dayPlanYes(
  sb: SupabaseClient, userId: string, history: readonly SharedTurn[], ctx: RunContext, act: Act, port?: DayHandoffPort,
): Promise<string | null> {
  if (!isExplicitApproval(ctx.said) || CHANGES.test(ctx.said ?? "")) return null;
  const { data, error } = await sb.from("zad_brain_runs").select("prompt_sizes").eq("user_id", userId).eq("trigger", "chat")
    .gte("started_at", new Date(Date.now() - FRESH_MS).toISOString()).order("started_at", { ascending: false }).limit(1);
  if (error) return null;
  const plan = (data?.[0] as { prompt_sizes?: { day_plan?: StoredDayPlan } } | undefined)?.prompt_sizes?.day_plan;
  if (!plan?.plan_key || plan.after !== askedBeforeReply(history)) return null;
  // A reply that left it between two people («كريم أو سامي») was not one plan: the model asks which.
  const names = (await (port ?? supabaseDayPort(sb)).household(userId).catch(() => null))?.members.flatMap((m) => m.alias ? [m.alias] : []) ?? [];
  const shown = String(history.findLast((t) => t?.role === "assistant")?.text ?? "");
  if (names.some((a) => names.some((b) => a !== b && new RegExp(`${esc(a)}\\s+(?:أو|او|ولا)\\s+${esc(b)}`).test(shown)))) return null;
  const reply = await execFamilyDay(sb, userId, { action: "apply", day: plan.day, plan_key: plan.plan_key, said: plan.said }, ctx, port, act);
  return reply.startsWith("مرفوض") ? null : customerLine(reply);
}

export interface StoredDayPlan { day: string; plan_key: string; said?: unknown; after: string }
