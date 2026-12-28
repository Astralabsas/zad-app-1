// Weekly confirmed errand/chore load for fair family day planning (Decision Engine Row 6).
// Only rows with a real confirmation timestamp (`done_at` / `completed_at` IS NOT NULL) count:
// agreeing to an errand is NOT doing it (#1535).
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isMinorMeshMember } from "../_shared/familyAgentMesh.ts";
import type { Home } from "./familyDayNeeds.ts";
import { NO_OUTCOMES, type Outcomes, type Topic } from "./familyDayOutcome.ts";
import { isVirtual } from "./familyDayPeople.ts";

export type WeeklyLoad = ReadonlyMap<string, number>;
export const NO_LOAD: WeeklyLoad = new Map();

const WEEK_MS = 7 * 86_400_000;

/** Counts confirmed errands (`done_at`) and chores (`completed_at`) per adult in the last 7 days. */
export async function loadWeeklyLoad(
  sb: SupabaseClient,
  home: Home,
  familyId: string,
  nowMs = Date.now(),
): Promise<WeeklyLoad> {
  const counts = new Map<string, number>();
  const adults = home.members.filter((m) => !isMinorMeshMember(m) && !isVirtual(m.userId));
  const adultIds = adults.map((m) => m.userId);
  if (adultIds.length === 0) return counts;

  const byMemberId = new Map(adults.map((m) => [m.memberId, m.userId]));
  const sinceIso = new Date(nowMs - WEEK_MS).toISOString();
  const bump = (uid: string) => counts.set(uid, (counts.get(uid) ?? 0) + 1);

  const [errandsRes, choresRes] = await Promise.all([
    sb.from("zad_agent_handoffs")
      .select("to_user_id,done_at")
      .eq("handoff_kind", "errand")
      .in("to_user_id", adultIds)
      .not("done_at", "is", null)
      .gte("done_at", sinceIso)
      .limit(200),
    familyId
      ? sb.from("family_chores")
        .select("assigned_to,completed_at")
        .eq("family_id", familyId)
        .eq("is_completed", true)
        .not("completed_at", "is", null)
        .gte("completed_at", sinceIso)
        .limit(200)
      : { data: [], error: null },
  ]);

  if (!errandsRes.error) {
    for (const r of (errandsRes.data ?? []) as Array<{ to_user_id?: string | null; done_at?: string | null }>) {
      if (r.to_user_id && r.done_at) bump(r.to_user_id);
    }
  }
  if (!choresRes.error) {
    for (const r of (choresRes.data ?? []) as Array<{ assigned_to?: string | null; completed_at?: string | null }>) {
      const uid = r.assigned_to ? byMemberId.get(r.assigned_to) : undefined;
      if (uid && r.completed_at) bump(uid);
    }
  }
  return counts;
}

/** Stable sort: not held back first, then fewer confirmed errands/chores this week, then who did it last. */
export function sortByFairness<T extends { userId: string }>(
  adults: readonly T[], load: WeeklyLoad, outcomes: Outcomes = NO_OUTCOMES, topic: Topic = "errand",
): T[] {
  const held = (a: T) => Number(outcomes.heldBack(a.userId, topic)), last = outcomes.didLast(topic);
  return adults.toSorted((a, b) =>
    held(a) - held(b) || (load.get(a.userId) ?? 0) - (load.get(b.userId) ?? 0) || Number(b.userId === last) - Number(a.userId === last)
  );
}

/** Said only when what happened last time decided who goes, and only the good side of it. */
const SAY = {
  medicine: (who: string | null) => who === null ? "إنت اللي جبت الدوا آخر مرة" : `${who} اللي جاب الدوا آخر مرة`,
  errand: (who: string | null) => who === null ? "إنت اللي عملت المشوار ده آخر مرة" : `${who} اللي عمل المشوار ده آخر مرة`,
};

export function lastTimeReason(picked: { userId: string; alias: string | null }, me: string, topic: Topic): string {
  return SAY[topic](picked.userId === me ? null : picked.alias ?? "حد تاني");
}

/** Why [picked] and not [carried]. No number and no zero: an errand between two others stays theirs, and nobody is kept score of. */
export function fairnessReason(
  picked: { userId: string; alias: string | null },
  carried: { userId: string; alias: string | null },
  me: string,
): string {
  const on = (p: { userId: string; alias: string | null }) => p.userId === me ? "عليك" : `على ${p.alias ?? "حد تاني"}`;
  return `كان ${on(carried)} مشاوير أكتر الأسبوع ده، فالمشوار ده ${on(picked)}`;
}
