// What happened last time, for who is suggested next. Only the order changes: nobody is removed, and no reason is read.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isMinorMeshMember } from "../_shared/familyAgentMesh.ts";
import { freeAdult } from "../_shared/freeAdult.ts";
import type { Home } from "./familyDayNeeds.ts";
import { isVirtual } from "./familyDayPeople.ts";
import { verdictOf } from "./familyQuestion.ts";
import { medical, type WorkNote } from "./familyWork.ts";

export type Topic = "medicine" | "errand";
export interface Outcomes {
  /** Their two newest outcomes on it are both a no. */
  heldBack(userId: string, topic: Topic): boolean;
  /** Who really did it last. */
  didLast(topic: Topic): string | null;
}
export const NO_OUTCOMES: Outcomes = { heldBack: () => false, didLast: () => null };

export interface OutcomeRow {
  handoff_kind?: string | null;
  to_user_id?: string | null;
  status?: string | null;
  done_at?: string | null;
  created_at?: string | null;
  payload?: { message?: string; question?: string; answer?: string; notes?: WorkNote[] } | null;
}

const DAYS_MS = 28 * 86_400_000;

export function outcomesOf(rows: readonly OutcomeRow[]): Outcomes {
  const all: Array<{ user: string; topic: Topic; did: boolean; at: number }> = [];
  for (const r of rows) {
    // shortcut: the topic is read from the words, so a medicine named without «دوا» counts as an errand; store a topic on the row when that matters.
    const topic: Topic = medical(r.payload?.message ?? r.payload?.question ?? "") ? "medicine" : "errand";
    const add = (user: string | null | undefined, did: boolean, at: string | null | undefined) => {
      if (user && at) all.push({ user, topic, did, at: Date.parse(at) });
    };
    // A note that closes a part did it; one that only says they cannot is a no. Its words are not read.
    const notes = (r.payload?.notes ?? []).filter((n) => n.parts?.length || n.cant?.length);
    for (const n of notes) add(n.by, !!n.parts?.length, n.at);
    if (notes.some((n) => n.by === r.to_user_id)) continue;
    if (r.done_at) add(r.to_user_id, true, r.done_at);
    else if (r.status === "declined" || (r.handoff_kind === "agent_ask" && verdictOf(r.payload?.answer ?? "") === "no")) {
      add(r.to_user_id, false, r.created_at);
    }
  }
  all.sort((a, b) => b.at - a.at);
  return {
    heldBack: (userId, topic) => {
      const two = all.filter((o) => o.user === userId && o.topic === topic).slice(0, 2);
      return two.length === 2 && two.every((o) => !o.did);
    },
    didLast: (topic) => all.find((o) => o.topic === topic && o.did)?.user ?? null,
  };
}

/** One read of the family's last 28 days. A failed read = no outcomes, and the plan goes on. */
export async function loadOutcomes(sb: SupabaseClient, home: Home, familyId: string, nowMs = Date.now()): Promise<Outcomes> {
  const adults = home.members.filter((m) => !isMinorMeshMember(m) && !isVirtual(m.userId)).map((m) => m.userId);
  if (!familyId || adults.length === 0) return NO_OUTCOMES;
  try {
    const { data, error } = await sb.from("zad_agent_handoffs")
      .select("handoff_kind,to_user_id,status,done_at,created_at,payload")
      .eq("family_id", familyId)
      .in("handoff_kind", ["errand", "agent_ask"])
      .gte("created_at", new Date(nowMs - DAYS_MS).toISOString())
      .order("created_at", { ascending: false })
      .limit(200);
    return error ? NO_OUTCOMES : outcomesOf((data ?? []) as OutcomeRow[]);
  } catch {
    return NO_OUTCOMES;
  }
}

/** freeAdult, asking somebody who could not the last two times only when nobody else is free at that hour. */
export function freeFirst(
  slot: Parameters<typeof freeAdult>[0], me: string, adults: Parameters<typeof freeAdult>[2], busy: Parameters<typeof freeAdult>[3],
  outcomes: Outcomes, topic: Topic,
): ReturnType<typeof freeAdult> {
  return freeAdult(slot, me, adults.filter((a) => !outcomes.heldBack(a.userId, topic)), busy) ?? freeAdult(slot, me, adults, busy);
}
