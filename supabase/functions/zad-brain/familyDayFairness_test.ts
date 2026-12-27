import { assertEquals } from "jsr:@std/assert@1";
import type { Home } from "./familyDayNeeds.ts";
import { fairnessReason, loadWeeklyLoad, sortByFairness } from "./familyDayFairness.ts";

const DAD = "11111111-1111-4111-8111-111111111111";
const MOM = "22222222-2222-4222-8222-222222222222";
const KID = "44444444-4444-4444-8444-444444444444";
const NOW = Date.parse("2026-12-29T07:00:00Z");

const home: Home = {
  sender: { userId: DAD, memberId: "m-1", alias: "بابا", role: "admin", chatId: null, familyId: "fam", memberKind: "parent", birthYear: null, childMode: false },
  members: [
    { userId: DAD, memberId: "m-1", alias: "بابا", role: "admin", chatId: null, familyId: "fam", memberKind: "parent", birthYear: null, childMode: false },
    { userId: MOM, memberId: "m-2", alias: "ماما", role: "member", chatId: null, familyId: "fam", memberKind: "parent", birthYear: null, childMode: false },
    { userId: KID, memberId: "m-4", alias: "يوسف", role: "child", chatId: null, familyId: "fam", memberKind: "child", birthYear: null, childMode: true },
  ],
};

function mockSb(tables: Record<string, Array<Record<string, unknown>>>) {
  return {
    from: (table: string) => {
      let rows = tables[table] ?? [];
      const b: Record<string, unknown> = {};
      const keep = (f: (r: Record<string, unknown>) => boolean) => (rows = rows.filter(f), b);
      for (const m of ["select", "limit"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => keep((r) => r[c] === v);
      b.in = (c: string, v: unknown[]) => keep((r) => v.includes(r[c]));
      b.not = (c: string, _op: string, v: unknown) => keep((r) => (r[c] ?? null) !== v);
      b.gte = (c: string, v: string) => keep((r) => String(r[c] ?? "") >= v);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: rows, error: null }).then(ok);
      return b;
    },
    // deno-lint-ignore no-explicit-any
  } as any;
}

Deno.test("loadWeeklyLoad counts only confirmed errands and chores from the last 7 days", async () => {
  const twoDaysAgo = new Date(NOW - 2 * 86_400_000).toISOString();
  const tenDaysAgo = new Date(NOW - 10 * 86_400_000).toISOString();
  const sb = mockSb({
    zad_agent_handoffs: [
      { handoff_kind: "errand", to_user_id: DAD, status: "done", done_at: twoDaysAgo },
      { handoff_kind: "errand", to_user_id: DAD, status: "done", done_at: twoDaysAgo },
      // Agreed-only (done_at null) must NOT count (#1535).
      { handoff_kind: "errand", to_user_id: MOM, status: "done", done_at: null },
      { handoff_kind: "errand", to_user_id: MOM, status: "accepted", done_at: null },
      // Older than 7 days must NOT count.
      { handoff_kind: "errand", to_user_id: MOM, status: "done", done_at: tenDaysAgo },
      // Child ignored.
      { handoff_kind: "errand", to_user_id: KID, status: "done", done_at: twoDaysAgo },
    ],
    family_chores: [
      { family_id: "fam", assigned_to: "m-1", is_completed: true, completed_at: twoDaysAgo },
      { family_id: "fam", assigned_to: "m-2", is_completed: false, completed_at: null },
      { family_id: "fam", assigned_to: "m-2", is_completed: true, completed_at: tenDaysAgo },
    ],
  });
  const load = await loadWeeklyLoad(sb, home, "fam", NOW);
  assertEquals(load.get(DAD), 3);
  assertEquals(load.get(MOM) ?? 0, 0);
  assertEquals(load.get(KID) ?? 0, 0);
});

Deno.test("fewer done this week goes first, ties keep their order", () => {
  const adults = [{ userId: DAD, alias: "بابا" }, { userId: MOM, alias: "ماما" }];
  assertEquals(sortByFairness(adults, new Map()).map((a) => a.userId), [DAD, MOM]);
  assertEquals(sortByFairness(adults, new Map([[DAD, 2], [MOM, 2]])).map((a) => a.userId), [DAD, MOM]);
  assertEquals(sortByFairness(adults, new Map([[DAD, 3], [MOM, 0]])).map((a) => a.userId), [MOM, DAD]);
});

Deno.test("the reason keeps no score: no number, no zero", () => {
  const dad = { userId: DAD, alias: "بابا" }, mom = { userId: MOM, alias: "ماما" };
  assertEquals(fairnessReason(mom, dad, DAD), "كان عليك مشاوير أكتر الأسبوع ده، فالمشوار ده على ماما");
  assertEquals(fairnessReason(dad, mom, DAD), "كان على ماما مشاوير أكتر الأسبوع ده، فالمشوار ده عليك");
  assertEquals(fairnessReason(dad, mom, KID), "كان على ماما مشاوير أكتر الأسبوع ده، فالمشوار ده على بابا");
});
