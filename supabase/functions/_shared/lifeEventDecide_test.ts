import { assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { decideLifeEventForApp, decideLifeEvent } from "./lifeEventDecide.ts";

type Op = { table: string; op: string; data?: unknown; eq: Array<[string, unknown]> };
type RpcCall = { name: string; intent: Record<string, unknown> };

/** A fake client: one life event row (owned by `owner`), and a record of every write and RPC call. */
function fake(
  row: Record<string, unknown> | null,
  owner: string,
  door: () => Record<string, unknown> = () => ({ ok: true, duplicate: false, row_id: "appt-1", payload: {} }),
  clashRows: unknown[] = [],
) {
  const ops: Op[] = [];
  const rpcs: RpcCall[] = [];
  const sb = {
    from(table: string) {
      const q: Op = { table, op: "select", eq: [] };
      const chain: Record<string, unknown> = {
        select: () => chain,
        insert: (data: unknown) => { q.op = "insert"; q.data = data; return chain; },
        update: (data: unknown) => { q.op = "update"; q.data = data; ops.push(q); return chain; },
        eq: (k: string, v: unknown) => { q.eq.push([k, v]); return chain; },
        maybeSingle: () => {
          if (q.op === "insert") { ops.push(q); return Promise.resolve({ data: { id: "appt-1" }, error: null }); }
          const mine = q.eq.some(([k, v]) => k === "user_id" && v === owner);
          return Promise.resolve({ data: mine ? row : null, error: null });
        },
        or: () => chain,
        limit: () => chain,
        then: (r: (v: unknown) => unknown) => Promise.resolve({ data: table === "zad_appointments" ? clashRows : undefined, error: null }).then(r),
      };
      return chain;
    },
    rpc(name: string, args: { p_intent: Record<string, unknown> }) {
      if (name === "zad_market_timezone") return Promise.resolve({ data: "UTC", error: null });
      rpcs.push({ name, intent: args.p_intent });
      return Promise.resolve({ data: door(), error: null });
    },
  } as unknown as SupabaseClient;
  return { sb, ops, rpcs };
}

const ahead = new Date(Date.now() + 3 * 86_400_000).toISOString();
const base = { id: "e1", kind: "appointment", title: "موعد تحليل دم", event_at: ahead, place: "معمل البرج", action_hint: null, link: null, status: "proposed", appointment_id: null };

Deno.test("life event: «أيوة» makes one reminded appointment through the one door, from the row's own facts", async () => {
  const { sb, ops, rpcs } = fake(base, "u1");
  assertEquals(await decideLifeEvent(sb, "u1", "e1", true), { ok: true, status: "confirmed", appointment_id: "appt-1" });
  assertEquals(ops.filter((o) => o.op === "insert" && o.table === "zad_appointments").length, 0);
  assertEquals(rpcs.length, 1);
  assertEquals(rpcs[0].name, "zad_commit_intent");
  const intent = rpcs[0].intent;
  assertEquals([intent.user_id, intent.kind, intent.client_event_id, intent.source], ["u1", "appointment.added", "life_event_decide:e1", "manual"]);
  const appt = intent.payload as Record<string, unknown>;
  assertEquals(
    [appt.title, appt.kind, appt.starts_at, appt.place_label, appt.remind_minutes_before, appt.recurrence, appt.source],
    ["موعد تحليل دم", "medical", ahead, "معمل البرج", 120, "once", "notification"],
  );
  const upd = ops.find((o) => o.op === "update")!;
  assertEquals((upd.data as { status: string }).status, "confirmed");
});

Deno.test("life event: someone else's event, a «لأ», a past date or an answered card make no appointment", async () => {
  for (const [row, user, yes, status] of [
    [base, "intruder", true, "not_found"],
    [base, "u1", false, "dismissed"],
    [{ ...base, event_at: new Date(Date.now() - 60_000).toISOString() }, "u1", true, "dismissed"],
    [{ ...base, kind: "result_ready" }, "u1", true, "dismissed"],
    [{ ...base, status: "confirmed", appointment_id: "a0" }, "u1", true, "confirmed"],
  ] as const) {
    const { sb, ops, rpcs } = fake(row, "u1");
    assertEquals((await decideLifeEvent(sb, user, "e1", yes)).status, status);
    assertEquals(ops.filter((o) => o.op === "insert").length, 0);
    assertEquals(rpcs.length, 0);
  }
});

Deno.test("life event: a door refusal returns appointment_failed and leaves the event untouched", async () => {
  const { sb, ops, rpcs } = fake(base, "u1", () => ({ ok: false, reason: "appt_title_invalid" }));
  assertEquals(await decideLifeEvent(sb, "u1", "e1", true), { ok: false, status: "appointment_failed" });
  assertEquals(rpcs.length, 1);
  assertEquals(ops.filter((o) => o.op === "update").length, 0);
});

const clash = [{ id: "a9", title: "دكتور الأسنان", starts_at: base.event_at, recurrence: "once", for_person: null, place_label: null, status: "upcoming" }];

Deno.test("life event: a clash returns the guard's question and writes nothing", async () => {
  const { sb, ops, rpcs } = fake(base, "u1", undefined, clash);
  const r = await decideLifeEvent(sb, "u1", "e1", true);
  assertEquals([r.ok, r.status, r.conflicts?.[0].kind], [false, "conflict", "clash"]);
  assertEquals(r.conflicts![0].say.includes("دكتور الأسنان"), true);
  assertEquals(rpcs.length, 0);
  assertEquals(ops.filter((o) => o.op === "update" || o.op === "insert").length, 0);
});

Deno.test("life event: «احجز برضه» over a clash writes once through the door", async () => {
  const { sb, rpcs } = fake(base, "u1", undefined, clash);
  assertEquals(await decideLifeEvent(sb, "u1", "e1", true, { source: "confirm" }, true), { ok: true, status: "confirmed", appointment_id: "appt-1" });
  assertEquals(rpcs.length, 1);
});

Deno.test("life event app door: no flag books as before, even over a clash", async () => {
  const { sb, rpcs } = fake(base, "u1", undefined, clash);
  const r = await decideLifeEventForApp(sb, "u1", "e1", { yes: true });
  assertEquals([r.http, r.out.status], [200, "confirmed"]);
  assertEquals(rpcs.length, 1);
});

Deno.test("life event app door: ask_conflict over a clash is a 200 conflict with say and no write", async () => {
  const { sb, rpcs } = fake(base, "u1", undefined, clash);
  const r = await decideLifeEventForApp(sb, "u1", "e1", { yes: true, ask_conflict: true });
  assertEquals([r.http, r.out.ok, r.out.status], [200, false, "conflict"]);
  assertEquals(r.out.say![0].includes("دكتور الأسنان"), true);
  assertEquals(rpcs.length, 0);
});

Deno.test("life event app door: confirm_conflict books once", async () => {
  const { sb, rpcs } = fake(base, "u1", undefined, clash);
  const r = await decideLifeEventForApp(sb, "u1", "e1", { yes: true, ask_conflict: true, confirm_conflict: true });
  assertEquals([r.http, r.out.status], [200, "confirmed"]);
  assertEquals(rpcs.length, 1);
});
