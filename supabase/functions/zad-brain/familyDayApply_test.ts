import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import { MUTATING_TOOLS, freshContext, validateTool } from "./validators.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const MOM = "22222222-2222-4222-8222-222222222222";
const KID = "33333333-3333-4333-8333-333333333333";
const DAD2 = "44444444-4444-4444-8444-444444444444";
const day = "2026-12-20";
const appt = (id: string, title: string, kind: string, starts_at: string, for_person: string | null, cost: number | null = null): Row =>
  ({ id, title, kind, starts_at, user_id: ME, status: "upcoming", for_person, expected_cost: cost });

const decisions: Row[] = [];
let decisionError: { message: string } | null = null;

function fakeSb(tables: Record<string, Row[]>, role = "admin") {
  const all: Record<string, Row[]> = {
    family_members: [{ user_id: ME, family_id: "fam", is_home: true, role }],
    zad_users: [{ id: ME, timezone: "Africa/Cairo", country: "EG" }],
    zad_household_staff: [], zad_trips: [], family_groups: [{ id: "fam", two_ok_above: null }],
    ...tables,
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
      b.insert = (row: Row) => (decisions.push(row), Promise.resolve({ error: decisionError }));
      b.maybeSingle = () => (single = true, b);
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const mem = (userId: string, alias: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${alias}`, alias, role: "member", chatId: null, familyId: "fam", memberKind: null, birthYear: null, ...extra });

function fakePort(opts: { failFor?: string; members?: MeshMember[] } = {}) {
  const rows: AgentHandoffRecord[] = [];
  const port: DayHandoffPort = {
    household: () => Promise.resolve({ sender: mem(ME, "بابا", { role: "admin" }), members: opts.members ?? [mem(ME, "بابا"), mem(MOM, "ماما"), mem(KID, "يوسف", { memberKind: "child", childMode: true })] }),
    insert: (r) => {
      if (r.to_user_id === opts.failFor) return Promise.resolve("boom");
      rows.push(r);
      return Promise.resolve(null);
    },
    dayParts: (_f, d) =>
      Promise.resolve(rows.filter((r) => r.payload.day === d).toReversed().map((r) => ({ to: r.to_user_id, status: "pending", message: String(r.payload.message) }))),
  };
  return { port, rows };
}

const plan = [
  appt("a1", "دكتور", "medical", "2026-12-20T15:00:00Z", "ماما"),
  appt("a2", "كافيه", "personal", "2026-12-20T15:30:00Z", null),
  appt("a3", "درس", "personal", "2026-12-20T09:00:00Z", "يوسف"),
  appt("a4", "جارة", "personal", "2026-12-20T10:00:00Z", "جارتنا"),
];
const mesh = async (run: () => unknown) => {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try { await run(); } finally { before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before); }
};
const ctxSaying = (said: string) => ({ ...freshContext(ME), said });
const keyOf = (out: string) => out.match(/plan_key=(\S+)/)?.[1] ?? "";

Deno.test("plan shows each adult member's own part and a key; apply needs approval, a current key, an adult caller", () =>
  mesh(async () => {
    const { port, rows } = fakePort();
    const out = await execFamilyDay(fakeSb({ zad_appointments: plan }), ME, { day }, freshContext(ME), port);
    assertStringIncludes(out, "ماما: «دكتور»");
    assertEquals(out.includes("يوسف"), false);
    assertEquals(out.includes("جارتنا"), false);
    const key = keyOf(out);
    assertEquals(key.length > 0, true);
    const apply = (said: string, k = key, role = "admin") =>
      execFamilyDay(fakeSb({ zad_appointments: plan }, role), ME, { day, action: "apply", plan_key: k }, ctxSaying(said), port);
    assertStringIncludes(await apply("وريني الأول"), "موافقة العميل الصريحة");
    assertStringIncludes(await apply("اه", "stale"), "اتغيّرت");
    assertStringIncludes(await apply("اه", key, "child"), "قاصر");
    assertEquals(rows.length, 0);
  }));

Deno.test("apply sends one handoff to the adult, not the child or a stranger; a second apply sends nothing", () =>
  mesh(async () => {
    const { port, rows } = fakePort();
    const sb = fakeSb({ zad_appointments: plan });
    const key = keyOf(await execFamilyDay(sb, ME, { day }, freshContext(ME), port));
    const ctx = ctxSaying("اه");
    const out = await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctx, port);
    assertEquals(rows.length, 1);
    assertEquals(rows[0].to_user_id, MOM);
    assertEquals(rows[0].handoff_kind, "errand");
    assertEquals(rows[0].family_id, "fam");
    assertStringIncludes(String(rows[0].payload.message), "دكتور");
    assertEquals(String(rows[0].payload.message).includes("كافيه"), false);
    assertStringIncludes(out, "لسه ماوصلش");
    assertStringIncludes(out, "مااتبعتش لقاصر: يوسف");
    assertEquals(ctx.mutationCount, 1);
    const again = await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), port);
    assertEquals(rows.length, 1);
    assertStringIncludes(again, "ولا حد");
    assertStringIncludes(again, "مااتبعتش تاني");
  }));

Deno.test("a failed insert is reported by name and retried alone; a changed plan is refused", () =>
  mesh(async () => {
    const dad2 = mem(DAD2, "عمو");
    const members = [mem(ME, "بابا"), mem(MOM, "ماما"), dad2];
    const two = [...plan, appt("a5", "صالون", "personal", "2026-12-20T07:00:00Z", "عمو")];
    const sb = fakeSb({ zad_appointments: two });
    const bad = fakePort({ failFor: DAD2, members });
    const key = keyOf(await execFamilyDay(sb, ME, { day }, freshContext(ME), bad.port));
    const out = await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), bad.port);
    assertStringIncludes(out, "اتسجّل للتوصيل (لسه ماوصلش، بيوصل لوحده على وكيل كل فرد خلال دقايق): ماما.");
    assertStringIncludes(out, "فشل التسجيل لـ: عمو (boom)");
    assertEquals(bad.rows.map((r) => r.to_user_id), [MOM]);
    const ok = { ...bad.port, insert: (r: AgentHandoffRecord) => (bad.rows.push(r), Promise.resolve(null)) };
    const retry = await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), ok);
    assertEquals(bad.rows.map((r) => r.to_user_id), [MOM, DAD2]);
    assertStringIncludes(retry, "عمو");
    const moved = fakeSb({ zad_appointments: two.slice(0, 2) });
    assertStringIncludes(await execFamilyDay(moved, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), ok), "اتغيّرت");
  }));

Deno.test("nothing to send for another member, nobody from another household, flag off", async () => {
  await mesh(async () => {
    const { port, rows } = fakePort({ members: [mem(ME, "بابا")] });
    const sb = fakeSb({ zad_appointments: plan });
    assertEquals(keyOf(await execFamilyDay(sb, ME, { day }, freshContext(ME), port)), "");
    assertStringIncludes(await execFamilyDay(sb, ME, { day, action: "apply", plan_key: "x" }, ctxSaying("اه"), port), "مفيش جزء");
    assertEquals(rows.length, 0);
    assertStringIncludes(await execFamilyDay(fakeSb({}), ME, { day, action: "apply", plan_key: "x" }, ctxSaying("اه"), port), "مفيش خطة");
  });
  Deno.env.set("ZAD_FAMILY_MESH", "0");
  try {
    assertStringIncludes(await execFamilyDay(fakeSb({}), ME, { day, action: "apply" }, ctxSaying("اه"), fakePort().port), "مش متاح");
  } finally { Deno.env.delete("ZAD_FAMILY_MESH"); }
});

Deno.test("wired: apply is a mutating tool that needs a plan_key", async () => {
  assertEquals(MUTATING_TOOLS.includes("plan_family_day"), true);
  assertEquals((await validateTool("plan_family_day", { day, action: "apply" }, null, freshContext(ME))).ok, false);
  assertEquals((await validateTool("plan_family_day", { day, action: "apply", plan_key: "k" }, null, freshContext(ME))).ok, true);
  assertEquals((await validateTool("plan_family_day", { day }, null, freshContext(ME))).ok, true);
  assertEquals((await validateTool("plan_family_day", { day, action: "x" }, null, freshContext(ME))).ok, false);
});

Deno.test("one hour, four people: two busy adults are no clash, the child's lesson goes to the free adult, work is never put off", () =>
  mesh(async () => {
    const uncle = mem(DAD2, "عمو");
    const { port, rows } = fakePort({ members: [mem(ME, "بابا"), mem(MOM, "ماما"), mem(KID, "يوسف", { memberKind: "child", childMode: true }), uncle] });
    const at = "2026-12-20T15:00:00Z";
    const sb = fakeSb({ zad_appointments: [
      appt("a1", "اجتماع", "work", at, null), appt("a2", "دكتور", "medical", at, "ماما"), appt("a3", "درس", "personal", at, "يوسف"),
    ] });
    const out = await execFamilyDay(sb, ME, { day }, freshContext(ME), port);
    assertEquals(out.includes("«اجتماع» و«دكتور»"), false);
    assertEquals(out.includes("«اجتماع» يتأجل"), false);
    assertStringIncludes(out, "«اجتماع» و«درس»");
    assertStringIncludes(out, "«درس» ممكن يروحه عمو");
    await execFamilyDay(sb, ME, { day, action: "apply", plan_key: keyOf(out) }, ctxSaying("اه"), port);
    assertEquals(rows.map((r) => r.to_user_id), [MOM, DAD2]);
    assertEquals(/درس/.test(String(rows[0].payload.message)), false);
    assertStringIncludes(String(rows[1].payload.message), "«درس» مع يوسف");
  }));

Deno.test("apply saves one day_plan decision with the options, the chosen one and why; a failed save still applies", () =>
  mesh(async () => {
    decisions.length = 0;
    const { port, rows } = fakePort();
    const sb = fakeSb({ zad_appointments: plan });
    const key = keyOf(await execFamilyDay(sb, ME, { day }, freshContext(ME), port));
    await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), port);
    assertEquals(decisions.length, 1);
    const d = decisions[0] as { user_id: string; kind: string; label: string; outcome: Record<string, unknown> };
    assertEquals([d.user_id, d.kind, d.label], [ME, "day_plan", `خطة يوم ${day}`]);
    assertEquals(d.outcome.plan_key, key);
    assertEquals(d.outcome.chosen, 1);
    const opts = d.outcome.options as Array<Record<string, unknown>>;
    assertEquals(opts.length >= 1, true);
    assertEquals(Object.keys(opts[0]).sort(), ["cost", "cost_text", "label", "per_member", "risk", "time_span"]);
    assertEquals(((opts[0].per_member as Array<{ alias: string }>)[0]).alias, "ماما");
    assertStringIncludes(String(d.outcome.reason), "الأرشح");
    // a second apply sends nothing, so it writes nothing
    await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), port);
    assertEquals(decisions.length, 1);
    // the row failing to save never undoes the errands
    decisions.length = 0;
    decisionError = { message: "boom" };
    try {
      const fresh = fakePort();
      const out = await execFamilyDay(sb, ME, { day, action: "apply", plan_key: key }, ctxSaying("اه"), fresh.port);
      assertEquals(fresh.rows.length, 1);
      assertStringIncludes(out, "لسه ماوصلش");
    } finally { decisionError = null; }
    assertEquals(rows.length, 1);
  }));
