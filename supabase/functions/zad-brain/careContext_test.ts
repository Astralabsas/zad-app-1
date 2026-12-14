import { assert, assertEquals } from "jsr:@std/assert@1";
import { careNightly, careReminderMuted } from "./careContext.ts";
import { guardGlucose } from "../_shared/or/glucoseGuard.ts";

const TODAY = "2026-12-14";
const DAY = Date.parse(`${TODAY}T00:00:00Z`);
const ago = (d: number) => new Date(DAY - d * 86_400_000).toISOString();

// Fake db: records every filter and write so the privacy test can assert on them.
function fakeDb(checks: Array<{ check_key: string; last_done: string | null }>, recent: unknown[] = []) {
  const log: Array<{ table: string; eq: Array<[string, unknown]> }> = [];
  const writes: Array<Record<string, unknown>> = [];
  const sb = {
    from: (table: string) => {
      const entry = { table, eq: [] as Array<[string, unknown]> };
      log.push(entry);
      const q: Record<string, unknown> = {
        select: () => q, gte: () => q, limit: () => q,
        eq: (c: string, v: unknown) => { entry.eq.push([c, v]); return q; },
        upsert: (row: Record<string, unknown>) => { writes.push(row); return Promise.resolve({ error: null }); },
        then: (res: (v: unknown) => unknown) => res({
          error: null,
          data: table === "zad_health_context" ? [{ condition: "diabetes" }] : table === "zad_care_checks" ? checks : recent,
        }),
      };
      return q;
    },
  };
  return { sb, log, writes };
}

Deno.test("flag off: nothing is read or written", async () => {
  Deno.env.delete("ZAD_CARE_PLANS");
  const { sb, log } = fakeDb([]);
  assertEquals(await careNightly(sb, "u1", TODAY), false);
  assertEquals(log.length, 0);
});

Deno.test("HbA1c boundary: 89 days is not due, 90 days is", async () => {
  Deno.env.set("ZAD_CARE_PLANS", "1");
  try {
    // everything else recent so only hba1c can trigger the card
    const rest = ["eye", "kidney_urine", "foot", "lipids"].map((k) => ({ check_key: k, last_done: TODAY }));
    const d = (n: number) => new Date(DAY - n * 86_400_000).toISOString().slice(0, 10);
    const a = fakeDb([...rest, { check_key: "hba1c", last_done: d(89) }]);
    assertEquals(await careNightly(a.sb, "u1", TODAY), false);
    const b = fakeDb([...rest, { check_key: "hba1c", last_done: d(90) }]);
    assertEquals(await careNightly(b.sb, "u1", TODAY), true);
    assert(String(b.writes[0].body).includes("التحليل التراكمي"));
  } finally {
    Deno.env.delete("ZAD_CARE_PLANS");
  }
});

Deno.test("mute: weekly cap, and two dismissals silence it", () => {
  assertEquals(careReminderMuted([], DAY), false);
  assertEquals(careReminderMuted([{ created_at: ago(3), status: "pending" }], DAY), true);
  assertEquals(careReminderMuted([{ created_at: ago(10), status: "acted" }], DAY), false);
  assertEquals(careReminderMuted([{ created_at: ago(20), status: "dismissed" }, { created_at: ago(40), status: "dismissed" }], DAY), true);
  assertEquals(careReminderMuted([{ created_at: ago(20), status: "dismissed" }], DAY), false);
});

Deno.test("privacy: every read and the card are for the person themself only", async () => {
  Deno.env.set("ZAD_CARE_PLANS", "1");
  try {
    const { sb, log, writes } = fakeDb([]);
    assertEquals(await careNightly(sb, "adult-member", TODAY), true);
    for (const l of log.filter((x) => x.eq.length > 0)) assertEquals(l.eq.filter(([c]) => c === "user_id").map(([, v]) => v), ["adult-member"], l.table);
    assertEquals(log.filter((x) => x.eq.length > 0).length, 3);
    assertEquals(writes.length, 1);
    assertEquals(writes[0].user_id, "adult-member");
    assert(!("household_id" in writes[0]) && !("owner_id" in writes[0]));
  } finally {
    Deno.env.delete("ZAD_CARE_PLANS");
  }
});

Deno.test("reply never suggests a dose", () => {
  const out = guardGlucose("لازم تاخد ١٠ وحدات أنسولين. اسأل دكتورك عن التراكمي.", "", true).text;
  assert(!/وحدات|١٠/.test(out) && out.includes("دكتورك"));
});
