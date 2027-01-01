// «خطة البيت» on the home page: the chat's «وصلنا لفين؟» (openPlan.ts) as lists, for the app to draw as they are.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { familyMeshEnabled } from "../_shared/familyAgentMesh.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { accountDialect } from "../_shared/notifyWording.ts";
import { accountTimeZone } from "./brainConsts.ts";
import { supabaseFamilyTurnPort } from "./familyQuestionTurn.ts";
import { loadPlan, moneyLine } from "./openPlan.ts";
import type { TaskState } from "./taskState.ts";

const MAX = 6;

export interface HomePlan { attention: string[]; left: string[]; set: string[]; done: string[]; done_count: number; money: string | null; more?: number;
  /** How a line stands, by the line as sent; a line not in it has no state. [alt] only for «cant». */
  states?: Record<string, { state: TaskState; alt?: string }> }

export async function homePlan(sb: SupabaseClient, userId: string): Promise<{ ok: boolean; plan?: HomePlan | null }> {
  try {
    // loadPlan says null for a child and for a failed read alike, so the child is told apart here.
    const scope = await loadFamilyScope(sb, userId);
    if (scope.degraded) return { ok: false };
    // Somebody alone already has these on the page.
    if (scope.members.length < 2 || scope.members.find((m) => m.id === userId)?.minor) return { ok: true, plan: null };
    const port = supabaseFamilyTurnPort(sb, userId, () => Promise.resolve(""));
    const me = familyMeshEnabled() ? await port.who.sender(userId) : null;
    const [tz, asks] = await Promise.all([
      accountTimeZone(sb, userId),
      me ? port.asks.freeRows("family_id", me.familyId, Date.now()) : [],
    ]);
    const plan = await loadPlan(sb, userId, { tz, day: null, asks: asks.filter((r) => r.from_user_id === userId || r.to_user_id === userId) });
    if (!plan) return { ok: false };
    if (!plan.now.length && !plan.left.length && !plan.set.length) return { ok: true, plan: null };
    const dialect = await accountDialect(sb, userId, "");
    const names = scope.members.map((m) => m.alias), word = (l: string) => inDialect(l, dialect, names);
    const say = (lines: string[]) => lines.slice(0, MAX).map(word);
    const more = [plan.now, plan.left, plan.set, plan.done].reduce((n, l) => n + Math.max(0, l.length - MAX), 0);
    const money = moneyLine(plan, false);
    const states = plan.states && Object.fromEntries(Object.entries(plan.states).map(([l, v]) => [word(l), v.alt ? { ...v, alt: word(v.alt) } : v]));
    return {
      ok: true,
      plan: {
        attention: say(plan.now), left: say(plan.left), set: say(plan.set), done: say(plan.done), done_count: plan.done.length,
        money: money && word(money), ...(more ? { more } : {}), ...(states ? { states } : {}),
      },
    };
  } catch (e) {
    console.error("[home_plan] failed:", e instanceof Error ? e.message : e);
    return { ok: false };
  }
}
