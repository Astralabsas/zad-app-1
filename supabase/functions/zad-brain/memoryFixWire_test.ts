import { assertEquals } from "jsr:@std/assert@1";
import { applyMemoryFix, familyHintLines, fillAskId } from "./memoryFixWire.ts";

// Minimal fake supabase: table -> rows; chain methods are no-ops that return the same rows.
// deno-lint-ignore no-explicit-any
const fakeSb = (tables: Record<string, any[]>): any => ({
  from: (t: string) => {
    const q: any = { select: () => q, eq: () => q, is: () => q, in: () => q, order: () => q, limit: () => q,
      then: (res: (v: unknown) => void) => res({ data: tables[t] ?? [], error: null }) };
    return q;
  },
});

const mem = [
  { id: "m1", note: "بحب القهوة بدون سكر" },
  { id: "m2", note: "ماما بتحب الشاي", shared_by: "ماما" },
  { id: "m3", note: "عندي عربية تويوتا" },
  { id: "m4", note: "عندي عربية قديمة" },
];
const rec = () => {
  const calls: Array<[string, Record<string, unknown>]> = [];
  return { calls, run: (t: string, i: Record<string, unknown>) => { calls.push([t, i]); return Promise.resolve({ wrote: true, result: "ok" }); } };
};

Deno.test("forget one own match runs delete_memory", async () => {
  const r = rec();
  assertEquals(await applyMemoryFix("انسى القهوة", mem, r.run), "ok");
  assertEquals(r.calls, [["delete_memory", { memory_id: "m1" }]]);
});

Deno.test("another member's memory is never touched", async () => {
  const r = rec();
  assertEquals(await applyMemoryFix("انسي الشاي", mem, r.run), null);
  assertEquals(r.calls.length, 0);
});

Deno.test("ambiguous match falls through", async () => {
  const r = rec();
  assertEquals(await applyMemoryFix("انسى عربية", mem, r.run), null);
  assertEquals(r.calls.length, 0);
});

Deno.test("unrelated text falls through", async () => {
  const r = rec();
  assertEquals(await applyMemoryFix("صباح الخير", mem, r.run), null);
});

Deno.test("fillAskId picks by alias, else asks which", async () => {
  const sb = fakeSb({
    zad_agent_handoffs: [
      { id: "a1", from_user_id: "u1", created_at: "2026-12-20T10:00:00Z", payload: { question: "فين الشاحن" } },
      { id: "a2", from_user_id: "u2", created_at: "2026-12-20T11:00:00Z", payload: { question: "ميعاد الدكتور" } },
    ],
    family_members: [{ user_id: "u1", alias: "ماما" }, { user_id: "u2", alias: "بابا" }],
  });
  assertEquals(await fillAskId(sb, "me", { reply: "آه" }, "ردّ على بابا آه"), { input: { reply: "آه", handoff_id: "a2" } });
  assertEquals("ask" in await fillAskId(sb, "me", { reply: "آه" }, "آه"), true);
  assertEquals(await fillAskId(sb, "me", { handoff_id: "x" }, "آه"), { input: { handoff_id: "x" } });
});

Deno.test("familyHintLines: waiting asks and one non-sensitive share offer", async () => {
  const now = Date.parse("2026-12-21T12:00:00Z");
  const sb = fakeSb({
    zad_agent_handoffs: [{ to_user_id: "u1", created_at: "2026-12-21T09:00:00Z", status: "delivered", payload: { question: "فين الشاحن" } }],
    zad_memory: [
      { id: "s1", note: "عندي اكتئاب وباخد علاج", evidence_count: 9, last_seen: "2026-12-20T00:00:00Z", family_id: null },
      { id: "s2", note: "بنحب الغدا يوم الجمعة", evidence_count: 4, last_seen: "2026-12-20T00:00:00Z", family_id: null },
    ],
  });
  const h = await familyHintLines(sb, "me", new Map([["u1", "ماما"]]), true, now);
  assertEquals(h.asks_waiting?.length, 1);
  assertEquals(h.share_offer?.includes("الغدا"), true);
  assertEquals(h.share_offer?.includes("اكتئاب"), false);
  assertEquals((await familyHintLines(sb, "me", new Map(), false, now)).share_offer, undefined);
});

Deno.test("familyHintLines: approvals_waiting only for a house-money holder with errands waiting", async () => {
  const now = Date.parse("2026-12-21T12:00:00Z");
  const row = { id: "h1", from_user_id: "u1", created_at: "2026-12-21T01:00:00Z", payload: { message: "لبن" } };
  const held = fakeSb({ zad_family_responsibilities: [{ family_id: "f", ends_at: null }], zad_agent_handoffs: [row] });
  assertEquals((await familyHintLines(held, "me", new Map([["u1", "ماما"]]), false, now)).approvals_waiting, "ماما مستني موافقتك على «لبن»");
  assertEquals((await familyHintLines(fakeSb({ zad_agent_handoffs: [row] }), "me", new Map(), false, now)).approvals_waiting, undefined);
});
