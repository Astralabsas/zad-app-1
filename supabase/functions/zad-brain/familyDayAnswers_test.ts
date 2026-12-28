import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { MeshMember } from "../_shared/familyAgentMesh.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import { familyHintLines } from "./memoryFixWire.ts";
import { freshContext } from "./validators.ts";

type Row = Record<string, unknown>;
const DAD = "11111111-1111-4111-8111-111111111111";
const MOM = "22222222-2222-4222-8222-222222222222";
const GRAN = "33333333-3333-4333-8333-333333333333";
const KID = "44444444-4444-4444-8444-444444444444";
const day = "2026-12-30";

const appt = (id: string, title: string, at: string, for_person: string | null): Row =>
  ({ id, title, kind: "personal", starts_at: `${day}T${at}:00Z`, user_id: DAD, status: "upcoming", for_person, expected_cost: null });

const tables: Record<string, Row[]> = {
  family_members: [{ user_id: DAD, family_id: "fam", is_home: true, role: "admin" }],
  zad_users: [{ id: DAD, timezone: "Africa/Cairo", country: "EG" }],
  zad_household_staff: [], zad_trips: [], family_groups: [{ id: "fam", two_ok_above: null }],
  zad_appointments: [
    appt("a1", "اجتماع الشغل", "13:00", null),
    appt("a2", "تمرين الولد", "13:00", "يوسف"),
    appt("a3", "دكتور الأسنان", "08:00", "ماما"),
    appt("a4", "زيارة الجيران", "16:00", "تيتا"),
  ],
  zad_agent_handoffs: [],
};

const sb = {
  from: (table: string) => {
    let rows = tables[table] ?? [], single = false;
    const b: Record<string, unknown> = {};
    for (const m of ["select", "order", "limit"]) b[m] = () => b;
    b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => r[c] === v), b);
    for (const m of ["not", "is", "in"]) b[m] = () => b;
    b.gte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) >= v), b);
    b.lte = (c: string, v: string) => (rows = rows.filter((r) => String(r[c]) <= v), b);
    b.maybeSingle = () => (single = true, b);
    b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
    return b;
  },
  rpc: () => Promise.resolve({ data: null, error: null }),
  // deno-lint-ignore no-explicit-any
} as any;

const mem = (userId: string, alias: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${alias}`, alias, role: "member", chatId: null, familyId: "fam", memberKind: null, birthYear: null, ...extra });
const members = [mem(DAD, "بابا", { role: "admin" }), mem(MOM, "ماما"), mem(GRAN, "تيتا"), mem(KID, "يوسف", { memberKind: "child", childMode: true })];

// The port writes to the same table the snapshot reads.
const sent = tables.zad_agent_handoffs;
const port: DayHandoffPort = {
  household: () => Promise.resolve({ sender: members[0], members }),
  insert: (r) => {
    sent.push({ ...r, status: "pending" } as unknown as Row);
    return Promise.resolve(null);
  },
  dayParts: (from, d) =>
    Promise.resolve(
      sent.filter((r) => r.from_user_id === from && (r.payload as Row).day === d).toReversed()
        .map((r) => ({ to: String(r.to_user_id), status: String(r.status), message: String((r.payload as Row).message) })),
    ),
};

const plan = () => execFamilyDay(sb, DAD, { day, action: "plan" }, undefined, port);
const apply = (out: string) =>
  execFamilyDay(sb, DAD, { day, action: "apply", plan_key: out.match(/plan_key=(\S+)/)?.[1] }, { ...freshContext(DAD), said: "اه" }, port);
const answer = (to: string, status: string) => sent.filter((r) => r.to_user_id === to).forEach((r) => r.status = status);
const hint = async () =>
  (await familyHintLines(sb, DAD, new Map(members.map((m) => [m.userId, m.alias!])), false, Date.parse(`${day}T06:00:00Z`))).plan_answers;

Deno.test("family day: parts are answered, the asker learns who, and a refusal re-solves without that person", async () => {
  assertEquals(await hint(), undefined);
  const first = await plan();
  assertStringIncludes(first, "«تمرين الولد» ممكن يروحه ماما");

  await apply(first);
  assertEquals(sent.map((r) => [r.to_user_id, r.handoff_kind, (r.payload as Row).day]), [[MOM, "errand", day], [GRAN, "errand", day]]);
  assertEquals(await hint(), [`خطة يوم ${day}: لسه ماردّش: ماما، تيتا`]);

  answer(GRAN, "done");
  answer(MOM, "declined");
  assertEquals(await hint(), [`خطة يوم ${day}: وافق ومستنيين تأكيده: تيتا | اعتذر: ماما`]);
  sent[1].done_at = `${day}T05:00:00Z`;
  assertEquals(await hint(), [`خطة يوم ${day}: خلّص وأكّد: تيتا | اعتذر: ماما`]);

  const second = await plan();
  assertStringIncludes(second, "«تمرين الولد» ممكن يروحه تيتا");
  assertEquals(second.includes("يروحه ماما"), false);
  assertStringIncludes(second, "ماما اعتذر عن جزءه");
  assertStringIncludes(second, "مابيتنقلش");
  // The practice is new to the gran: she is asked about it, and the one who refused is not.
  await apply(second);
  assertEquals(sent.slice(2).map((r) => r.to_user_id), [GRAN]);
  assertStringIncludes(String((sent[2].payload as Row).message), "«تمرين الولد» مع يوسف");
  assertStringIncludes(await plan(), "جزء تيتا زي ما هو");
  assertEquals((await plan()).includes("plan_key="), false);

  // The gran's own appointment moves: only she is asked again.
  tables.zad_appointments[3] = appt("a4", "زيارة الجيران", "17:00", "تيتا");
  const third = await plan();
  await apply(third);
  assertEquals(sent.slice(3).map((r) => r.to_user_id), [GRAN]);

  // The day has passed: no line.
  assertEquals((await familyHintLines(sb, DAD, new Map(), false, Date.parse("2026-12-31T06:00:00Z"))).plan_answers, undefined);
});
