import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { CHAT_TOOLS } from "./chatTools.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { CHILD_BLOCKED_TOOLS, freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";
import { execDelegateRoutine, runRoutineDelegations } from "./routineDelegationTool.ts";

type Row = Record<string, unknown>;
const U = "11111111-1111-4111-8111-111111111111";
const KID = "44444444-4444-4444-8444-444444444444";
const on = (n: string) => (n === "ZAD_ROUTINE_DELEGATION" ? "1" : undefined);
const off = (_n: string) => undefined;
// الجمعة ٢٠٢٦-١٢-١٨ ١٠:٠٠ بتوقيت القاهرة = ٠٨:٠٠ UTC
const FRI = new Date("2026-12-18T08:00:00Z");
const SAT = new Date("2026-12-19T08:00:00Z");

function fakeSb(opts: { tz?: string; revokeFails?: boolean; commitFails?: boolean; open?: string[]; created?: string } = {}) {
  const tables: Record<string, Row[]> = {
    zad_routine_delegations: [],
    zad_users: [{ id: U, timezone: opts.tz ?? "Africa/Cairo" }],
    zad_shopping_list: (opts.open ?? []).map((n) => ({ user_id: U, item_name: n, is_purchased: false })),
    family_members: [],
    zad_attention_sends: [],
  };
  const rpcCalls: Array<{ name: string; args: Record<string, unknown> }> = [];
  const events = new Set<string>();
  const sb = {
    from: (table: string) => {
      const filters: Array<(r: Row) => boolean> = [];
      let single = false, pending: Row[] | null = null, upd: Row | null = null;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "limit", "or", "order"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
      b.is = (c: string, v: unknown) => (filters.push((r) => (r[c] ?? null) === v), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (row: Row) => { const r = { id: `rule-${(tables[table] ??= []).length + 1}`, enabled: true, revoked_at: null, created_at: opts.created ?? "2026-12-01T00:00:00Z", ...row }; pending = [r]; tables[table].push(r); return b; };
      b.update = (p: Row) => (upd = p, b);
      let from = 0, to = Infinity;
      b.range = (a: number, z: number) => (from = a, to = z, b);
      b.then = (ok: (v: unknown) => unknown) => {
        const m = pending ?? (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        if (upd) m.forEach((r) => Object.assign(r, upd));
        return Promise.resolve({ data: single ? m[0] ?? null : m.slice(from, to + 1), error: null }).then(ok);
      };
      return b;
    },
    rpc: (name: string, args: Record<string, unknown> = {}) => {
      rpcCalls.push({ name, args });
      if (name === "zad_is_minor_user") return Promise.resolve({ data: args.p_who === KID, error: null });
      if (name === "zad_revoke_routine_delegation") {
        if (opts.revokeFails) return Promise.resolve({ data: null, error: { message: "boom" } });
        const r = tables.zad_routine_delegations.find((x) => x.id === args.p_rule_id)!;
        r.enabled = false; r.revoked_at = "now";
        return Promise.resolve({ data: { ok: true, revoked_at: "now" }, error: null });
      }
      if (name === "zad_commit_intent") {
        if (opts.commitFails) return Promise.resolve({ data: null, error: { message: "db down" } });
        const i = args.p_intent as { client_event_id: string; payload: { item_name: string } };
        const dup = events.has(i.client_event_id);
        events.add(i.client_event_id);
        if (!dup) tables.zad_shopping_list.push({ user_id: U, item_name: i.payload.item_name, is_purchased: false });
        return Promise.resolve({ data: { ok: true, duplicate: dup, row_id: "r" }, error: null });
      }
      return Promise.resolve({ data: null, error: null });
    },
  };
  // deno-lint-ignore no-explicit-any
  return { tables, rpcCalls, sb: sb as any };
}

const create = { action: "create", items: ["عيش", "بن"], weekday: "fri", hour: 9 };

Deno.test("create, list, stop", async () => {
  const { sb, tables } = fakeSb();
  assertStringIncludes(await execDelegateRoutine(sb, U, create, on), "وقّف الروتين");
  assertEquals(tables.zad_routine_delegations.length, 1);
  const row = tables.zad_routine_delegations[0];
  assertEquals([row.rule_kind, row.scope, row.requires_confirm, row.schedule_cron], ["recurring_staple", "shopping", false, "0 9 * * 5"]);
  assertStringIncludes(await execDelegateRoutine(sb, U, { action: "list" }, on), "عيش");
  assertStringIncludes(await execDelegateRoutine(sb, U, { action: "stop" }, on), "اتوقف");
  assertEquals(await execDelegateRoutine(sb, U, { action: "list" }, on), "مفيش روتين شغال دلوقتي.");
});

Deno.test("flag off refuses", async () => {
  const { sb, tables } = fakeSb();
  assertStringIncludes(await execDelegateRoutine(sb, U, create, off), "مش متاح");
  assertEquals(tables.zad_routine_delegations.length, 0);
});

Deno.test("child account refused; other kinds refused; caps", async () => {
  const f = fakeSb();
  assertStringIncludes(await execDelegateRoutine(f.sb, KID, create, on), "للبالغين");
  assertStringIncludes(await execDelegateRoutine(f.sb, U, { ...create, scope: "bills" }, on), "مش بتتفوّض");
  assertStringIncludes(await execDelegateRoutine(f.sb, U, { ...create, rule_kind: "bill_check" }, on), "مش بتتفوّض");
  const many = Array.from({ length: 11 }, (_, i) => `صنف${i}`);
  assertStringIncludes(await execDelegateRoutine(f.sb, U, { ...create, items: many }, on), "10");
  for (let i = 0; i < 5; i++) assertStringIncludes(await execDelegateRoutine(f.sb, U, create, on), "اتسجّل");
  assertStringIncludes(await execDelegateRoutine(f.sb, U, create, on), "وقّف واحد");
});

Deno.test("stop refuses another customer's rule and reports RPC failure as not done", async () => {
  const f = fakeSb({ revokeFails: true });
  await execDelegateRoutine(f.sb, U, create, on);
  assertStringIncludes(await execDelegateRoutine(f.sb, "someone-else", { action: "stop", rule_id: "rule-1" }, on), "مفيش روتين");
  const out = await execDelegateRoutine(f.sb, U, { action: "stop" }, on);
  assertStringIncludes(out, "ماتوقفش");
  assert(!out.startsWith("اتوقف"));
  assertEquals(f.tables.zad_routine_delegations[0].enabled, true);
});

Deno.test("validator: create needs a repeat ask in the customer's own message; child blocked; wiring", async () => {
  const ctx = freshContext(U);
  assertEquals((await validateTool("delegate_routine", create, {}, ctx)).ok, false);
  ctx.said = "كل جمعة ضيف العيش والبن للقايمة لوحدك";
  assertEquals((await validateTool("delegate_routine", create, {}, ctx)).ok, true);
  assertEquals((await validateTool("delegate_routine", create, { family: { mine: { role: "child" } } }, freshContext(U))).ok, false);
  assert(CHILD_BLOCKED_TOOLS.includes("delegate_routine"));
  assert(MUTATING_TOOLS.includes("delegate_routine"));
  assert(CHAT_TOOLS.some((t) => t.name === "delegate_routine"));
  Deno.env.set("ZAD_ROUTINE_DELEGATION", "1");
  try {
    assert(intentToolHints("كل جمعة ضيف العيش والبن للقايمة لوحدك").includes("delegate_routine"));
    assert(intentToolHints("وقّف الروتين").includes("delegate_routine"));
    assert(scopeToolsForSpecialist(CHAT_TOOLS, "pantry").some((t) => t.name === "delegate_routine"));
  } finally { Deno.env.delete("ZAD_ROUTINE_DELEGATION"); }
  assert(!intentToolHints("كل جمعة ضيف العيش والبن للقايمة").includes("delegate_routine"));
});

const pushes: string[] = [];
const push = (_u: string, _t: string, body: string) => { pushes.push(body); return Promise.resolve("sent"); };

Deno.test("runner: right weekday in customer's timezone, once per local day", async () => {
  pushes.length = 0;
  const f = fakeSb();
  await execDelegateRoutine(f.sb, U, create, on);
  // السبت: مش يومه.
  assertEquals((await runRoutineDelegations(f.sb, push, SAT, on)).added, 0);
  // الجمعة ٠٨:٠٠ UTC = ١٠ القاهرة.
  const r1 = await runRoutineDelegations(f.sb, push, FRI, on);
  assertEquals([r1.added, r1.notified], [2, 1]);
  assertStringIncludes(pushes[0], "ضفت عيش وبن للقايمة زي ما متفقين");
  assertStringIncludes(pushes[0], "وقّف الروتين");
  const r2 = await runRoutineDelegations(f.sb, push, new Date(FRI.getTime() + 3_600_000), on);
  assertEquals([r2.added, r2.notified], [0, 0]);
  assertEquals(f.tables.zad_shopping_list.length, 2);
  assertEquals(pushes.length, 1);
});

Deno.test("runner: timezone shifts the local day and hour", async () => {
  // الجمعة ٢٣:٣٠ UTC = السبت ٠٢:٣٠ في القاهرة... وفي نيويورك لسه الجمعة ١٨:٣٠.
  const t = new Date("2026-12-18T23:30:00Z");
  const cairo = fakeSb({ tz: "Africa/Cairo" });
  await execDelegateRoutine(cairo.sb, U, { ...create, hour: 2 }, on);
  assertEquals((await runRoutineDelegations(cairo.sb, push, t, on)).added, 0);
  const ny = fakeSb({ tz: "America/New_York" });
  await execDelegateRoutine(ny.sb, U, { ...create, hour: 9 }, on);
  assertEquals((await runRoutineDelegations(ny.sb, push, t, on)).added, 2);
});

Deno.test("runner: open item is not added twice, hour not reached waits, new rule not backfilled", async () => {
  const a = fakeSb({ open: ["عيش"] });
  await execDelegateRoutine(a.sb, U, create, on);
  assertEquals((await runRoutineDelegations(a.sb, push, FRI, on)).added, 1);
  const b = fakeSb();
  await execDelegateRoutine(b.sb, U, { ...create, hour: 12 }, on);
  assertEquals((await runRoutineDelegations(b.sb, push, FRI, on)).added, 0);
  const c = fakeSb({ created: "2026-12-18T07:30:00Z" }); // اتعملت ٩:٣٠ القاهرة بعد ميعاد ٩
  await execDelegateRoutine(c.sb, U, create, on);
  assertEquals((await runRoutineDelegations(c.sb, push, FRI, on)).added, 0);
});

Deno.test("runner: stopped rule and flag off do nothing; a failed commit is not counted as added", async () => {
  const f = fakeSb();
  await execDelegateRoutine(f.sb, U, create, on);
  await execDelegateRoutine(f.sb, U, { action: "stop" }, on);
  assertEquals((await runRoutineDelegations(f.sb, push, FRI, on)).rules, 0);
  const g = fakeSb();
  await execDelegateRoutine(g.sb, U, create, on);
  assertEquals((await runRoutineDelegations(g.sb, push, FRI, off)).rules, 0);
  const h = fakeSb({ commitFails: true });
  await execDelegateRoutine(h.sb, U, create, on);
  pushes.length = 0;
  const r = await runRoutineDelegations(h.sb, push, FRI, on);
  assertEquals([r.added, r.failed, r.notified, pushes.length], [0, 1, 0, 0]);
  assertEquals(h.tables.zad_routine_delegations[0].last_run_at, undefined);
});
