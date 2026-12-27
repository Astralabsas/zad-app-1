// Weekly confirmed errand/chore load for fair family day planning (Decision Engine Row 6).
// Only rows with a real confirmation timestamp (`done_at` / `completed_at` IS NOT NULL) count:
// agreeing to an errand is NOT doing it (#1535).
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isMinorMeshMember } from "../_shared/familyAgentMesh.ts";
import type { Home } from "./familyDayNeeds.ts";
import { isVirtual } from "./familyDayPeople.ts";

export type WeeklyLoad = ReadonlyMap<string, number>;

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

/** Stable sort putting adults with fewer confirmed errands/chores this week first. */
export function sortByFairness<T extends { userId: string }>(adults: readonly T[], load: WeeklyLoad): T[] {
  return adults.toSorted((a, b) => (load.get(a.userId) ?? 0) - (load.get(b.userId) ?? 0));
}

const errandCountText = (n: number): string =>
  n === 1 ? "مشوار واحد" : n === 2 ? "مشوارين" : n <= 10 ? `${n} مشاوير` : `${n} مشوار`;

const whoLabel = (p: { userId: string; alias: string | null }, me: string): string =>
  p.userId === me ? "إنت" : p.alias ?? "الفرد ده";

/**
 * Plain Arabic explanation when `picked` has strictly fewer confirmed errands/chores this week
 * than another free adult in `others`. Returns `null` when everyone is tied (no history).
 */
export function fairnessReason(
  picked: { userId: string; alias: string | null },
  others: readonly { userId: string; alias: string | null }[],
  me: string,
  load: WeeklyLoad,
): string | null {
  const mine = load.get(picked.userId) ?? 0;
  let heaviest: { p: { userId: string; alias: string | null }; count: number } | null = null;
  for (const o of others) {
    if (o.userId === picked.userId) continue;
    const c = load.get(o.userId) ?? 0;
    if (c > mine && (!heaviest || c > heaviest.count)) heaviest = { p: o, count: c };
  }
  if (!heaviest) return null;

  const pickedName = whoLabel(picked, me);
  const otherName = whoLabel(heaviest.p, me);
  if (mine === 0) {
    return `مشاوير ${pickedName} الأسبوع ده: 0، و${otherName}: ${errandCountText(heaviest.count)}`;
  }
  return `مشاوير ${pickedName} الأسبوع ده: ${errandCountText(mine)}، أقل من ${otherName} (${errandCountText(heaviest.count)})`;
}
