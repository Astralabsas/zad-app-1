import { assertEquals } from "jsr:@std/assert@1";
import { dayPlanApply, dayPlanCard, isDayPlanAsk } from "./dayPlanCard.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const day = "2026-12-20";
const appt = (id: string, title: string, starts_at: string): Row =>
  ({ id, title, kind: "personal", starts_at, user_id: ME, status: "upcoming", for_person: null, expected_cost: null });

function fakeSb(status: Row) {
  const all: Record<string, Row[]> = {
    family_members: [{ user_id: ME, family_id: "fam", is_home: true, role: "admin" }],
    zad_users: [{ id: ME, timezone: "Africa/Cairo", country: "EG" }],
    zad_household_staff: [], zad_trips: [], family_groups: [{ id: "fam", two_ok_above: null }],
    zad_appointments: [appt("a1", "كافيه", "2026-12-20T15:00:00Z"), appt("a2", "اجتماع", "2026-12-20T15:00:00Z")],
  };
  return {
    from: (table: string) => {
      let rows = all[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), b);
      b.not = (c: string) => (rows = rows.filter((r) => r[c] != null), b);
      b.gte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) >= v), b);
      b.lte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) <= v), b);
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: (fn: string) => Promise.resolve({ data: fn === "zad_entitlement_status" ? status : null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}
const mesh = async (run: () => unknown) => {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try { await run(); } finally { before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before); }
};

Deno.test("card: open account gets the plan and its key", () => mesh(async () => {
  const c = await dayPlanCard(fakeSb({ tier: "free", chat_left: 5 }), ME, day);
  assertEquals(c.ok, true);
  assertEquals(c.locked, false);
  assertEquals(typeof c.plan?.plan_key, "string");
  assertEquals((c.plan?.options.length ?? 0) > 0, true);
  assertEquals((c.conflicts?.length ?? 0) > 0, true);
}));

Deno.test("card: a used-up free account still gets the conflicts, and no plan", () => mesh(async () => {
  const c = await dayPlanCard(fakeSb({ tier: "free", chat_left: 0 }), ME, day);
  assertEquals(c.locked, true);
  assertEquals(c.plan, null);
  assertEquals((c.conflicts?.length ?? 0) > 0, true);
}));

Deno.test("card: a premium account with no attempts counted is not locked", () => mesh(async () => {
  assertEquals((await dayPlanCard(fakeSb({ tier: "premium", chat_left: 0 }), ME, day)).locked, false);
}));

Deno.test("apply: a plan_key the card did not return is refused", () => mesh(async () => {
  const r = await dayPlanApply(fakeSb({ tier: "free", chat_left: 5 }), ME, { day, plan_key: "nope", option_index: 1 });
  assertEquals(r, { ok: false, error: "plan_changed" });
}));

Deno.test("apply: locked account is refused even with the right key", () => mesh(async () => {
  const key = (await dayPlanCard(fakeSb({ tier: "free", chat_left: 5 }), ME, day)).plan!.plan_key;
  assertEquals((await dayPlanApply(fakeSb({ tier: "free", chat_left: 0 }), ME, { day, plan_key: key })).error, "locked");
}));

Deno.test("ask detector", () => {
  assertEquals(isDayPlanAsk("رتبلي يوم بكرة"), true);
  assertEquals(isDayPlanAsk("صرفت ٥٠ على قهوة"), false);
});
