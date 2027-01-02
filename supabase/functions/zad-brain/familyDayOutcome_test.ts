import { assert, assertEquals } from "jsr:@std/assert@1";
import { type DayNeed, planErrand, type Home } from "./familyDayNeeds.ts";
import { loadOutcomes, type OutcomeRow, outcomesOf } from "./familyDayOutcome.ts";

const SAMI = "11111111-1111-4111-8111-111111111111";
const HUDA = "22222222-2222-4222-8222-222222222222";
const at = (day: number) => `2026-12-${day}T10:00:00Z`;
const errand = (to: string, day: number, p: Partial<OutcomeRow> = {}): OutcomeRow => ({
  handoff_kind: "errand", to_user_id: to, status: "declined", done_at: null, created_at: at(day), payload: { message: "خبز" }, ...p,
});
const done = (to: string, day: number) => errand(to, day, { status: "done", done_at: at(day) });

Deno.test("two noes hold back, one done after them clears it", () => {
  const two = [errand(SAMI, 20), errand(SAMI, 21)];
  assert(!outcomesOf(two.slice(0, 1)).heldBack(SAMI, "errand"));
  assert(outcomesOf(two).heldBack(SAMI, "errand"));
  const cleared = outcomesOf([...two, done(SAMI, 22)]);
  assert(!cleared.heldBack(SAMI, "errand"));
});

Deno.test("agreed or unanswered is nothing, and a medicine no does not touch errands", () => {
  const agreed = outcomesOf([errand(SAMI, 20, { status: "accepted" }), errand(SAMI, 21, { status: "done" }), errand(SAMI, 22, { status: "expired" })]);
  assert(!agreed.heldBack(SAMI, "errand"));
  const med = { payload: { message: "دوا الضغط" } };
  const o = outcomesOf([errand(SAMI, 20, med), errand(SAMI, 21, med)]);
  assert(o.heldBack(SAMI, "medicine"));
  assert(!o.heldBack(SAMI, "errand"));
});

Deno.test("asks: an answer that says no, and notes that did or cannot", () => {
  const ask = (day: number, payload: OutcomeRow["payload"]): OutcomeRow => ({
    handoff_kind: "agent_ask", to_user_id: SAMI, status: "done", done_at: at(day), created_at: at(day), payload,
  });
  const cant = ask(21, { question: "تقدر تجيب العيش؟", notes: [{ by: SAMI, name: "سامي", at: at(21), did: "مقدرش", cant: [0] }] });
  assert(outcomesOf([ask(20, { question: "تقدر تجيب العيش؟", answer: "لا مش هقدر" }), cant]).heldBack(SAMI, "errand"));
  const did = ask(22, { question: "تقدر تجيب العيش؟", notes: [{ by: HUDA, name: "هدى", at: at(22), did: "جبته", parts: [0] }] });
  assert(!outcomesOf([ask(20, { question: "تقدر تجيب العيش؟", answer: "لا مش هقدر" }), cant, { ...did, payload: { ...did.payload, notes: [{ by: SAMI, name: "سامي", at: at(22), did: "جبته", parts: [0] }] } }]).heldBack(SAMI, "errand"));
  // Not asked to do anything.
  assert(!outcomesOf([ask(20, { question: "هتتأخر النهارده؟", answer: "لا" }), ask(21, { question: "أكلت؟", answer: "لا" })]).heldBack(SAMI, "errand"));
});

Deno.test("a read error is no outcomes", async () => {
  const home = { members: [{ userId: SAMI, memberId: "m", memberKind: "parent", role: "admin", birthYear: null, childMode: false }] } as unknown as Home;
  const sb = { from: () => { throw new Error("down"); } };
  // deno-lint-ignore no-explicit-any
  const o = await loadOutcomes(sb as any, home, "fam");
  assert(!o.heldBack(SAMI, "errand"));
});

const person = (userId: string, alias: string, role: string) =>
  ({ userId, memberId: alias, alias, role, chatId: null, familyId: "fam", memberKind: "parent", birthYear: null, childMode: false });
const ME = "33333333-3333-4333-8333-333333333333";
const home = { sender: person(ME, "نور", "admin"), members: [person(SAMI, "سامي", "member"), person(HUDA, "هدى", "member")] } as unknown as Home;
const need = (kind: string, name: string) => ({ kind, name, price: null, inCharge: null, ownerId: null, hidden: false, endsOn: "2026-12-30" }) as unknown as DayNeed;
const plan = (rows: OutcomeRow[] | null, kind = "other", load = new Map<string, number>(), only?: string) =>
  planErrand({
    needs: [need(kind, "خبز")], tasks: [], assignments: [], me: ME, home, times: new Map(), nowMin: 0, load,
    refused: new Set(only ? [ME, SAMI, HUDA].filter((u) => u !== only) : [ME]), ...(rows && { outcomes: outcomesOf(rows) }),
  })!;
const NOES = [errand(SAMI, 20), errand(SAMI, 21)];

Deno.test("twice no goes after the other, at the same hour, and nothing is said", () => {
  assertEquals(plan(null).who?.alias, "سامي");
  const e = plan(NOES);
  assertEquals([e.who?.alias, e.startMin, e.fairReason], ["هدى", plan(null).startMin, null]);
});

Deno.test("the only free adult is still suggested", () => {
  assertEquals(plan(NOES, "other", new Map(), SAMI).who?.alias, "سامي");
});

Deno.test("one done clears it, and agreed is not done", () => {
  assertEquals(plan([...NOES, done(SAMI, 22)]).who?.alias, "سامي");
  assertEquals(plan([...NOES, errand(SAMI, 22, { status: "accepted" })]).who?.alias, "هدى");
});

Deno.test("no on medicine does not touch errands", () => {
  const med = NOES.map((r) => ({ ...r, payload: { message: "دوا" } }));
  assertEquals(plan(med).who?.alias, "سامي");
  assertEquals(plan(med, "medicine").who?.alias, "هدى");
});

Deno.test("nothing said about a person holds a no or a count, and no outcomes is the plan as before", () => {
  for (const e of [plan(NOES), plan(NOES, "other", new Map([[HUDA, 2]])), plan([...NOES, done(HUDA, 22)])]) {
    assert(!/رفض|اعتذر|مرتين|\d/.test(e.fairReason ?? ""), e.fairReason ?? "");
  }
  for (const load of [new Map<string, number>(), new Map([[SAMI, 2]])]) assertEquals(plan([], "other", load), plan(null, "other", load));
});

Deno.test("last time never moves a medicine's hour, and may move another errand's", () => {
  const go = (id: string, user: string, start: number) => ({ id: `appt:${id}`, title: "تمرين", priorityTier: "routine_outing", ownerUserId: user, participantUserIds: [user] });
  const tasks = [go("a", SAMI, 600), go("b", HUDA, 900)] as unknown as Parameters<typeof planErrand>[0]["tasks"];
  const assignments = tasks.map((t, n) => ({ taskId: t.id, action: "keep", assignedStartMin: n ? 900 : 600, assignedEndMin: n ? 960 : 660 })) as unknown as Parameters<typeof planErrand>[0]["assignments"];
  const out = (kind: string, rows: OutcomeRow[]) =>
    planErrand({ needs: [need(kind, "خبز")], tasks, assignments, me: ME, home, times: new Map(), nowMin: 0, refused: new Set([ME]), outcomes: outcomesOf(rows) })!;
  assertEquals(out("other", NOES).who?.alias, "هدى");
  const med = out("medicine", NOES.map((r) => ({ ...r, payload: { message: "دوا" } })));
  assertEquals([med.who?.alias, med.startMin], ["سامي", 660]);
});

Deno.test("a «ماقدرتش» on a plan part (declined after the yes) counts as a no, twice holds them back; waiting never counts as done", () => {
  const cant = (at: number): OutcomeRow => ({ handoff_kind: "errand", to_user_id: SAMI, status: "declined", done_at: null, created_at: new Date(Date.UTC(2026, 11, at)).toISOString(), payload: { message: "هات الخبز" } });
  const waiting: OutcomeRow = { handoff_kind: "errand", to_user_id: SAMI, status: "done", done_at: null, created_at: "2026-12-23T00:00:00Z", payload: { message: "هات الخبز" } };
  assert(outcomesOf([cant(20), cant(21)]).heldBack(SAMI, "errand"));
  assert(!outcomesOf([cant(20)]).heldBack(SAMI, "errand"));
  assert(!outcomesOf([cant(20), waiting]).heldBack(SAMI, "errand"));
});

Deno.test("a medicine due before the outing goes on an earlier trip of its own; due after it, or with no dose hour, it rides the outing", () => {
  // سامي is at the gym 16:00-17:00; both are free in the morning.
  const gym = [{ id: "appt:gym", title: "تمرين", priorityTier: "routine_outing", ownerUserId: SAMI, participantUserIds: [SAMI] }] as unknown as Parameters<typeof planErrand>[0]["tasks"];
  const kept = [{ taskId: "appt:gym", action: "keep", assignedStartMin: 960, assignedEndMin: 1020 }] as unknown as Parameters<typeof planErrand>[0]["assignments"];
  const go = (kind: string, firstMissing: number | null) => {
    const e = planErrand({ needs: [{ ...need(kind, "دوا الضغط"), firstMissing }], tasks: gym, assignments: kept, me: ME, home, times: new Map(), nowMin: 0, refused: new Set([ME]) })!;
    return [e.who?.alias, e.startMin, e.after ? "outing" : "trip"];
  };
  assertEquals(go("medicine", 14 * 60), ["هدى", 600, "trip"]);
  assertEquals(go("medicine", 20 * 60), ["سامي", 1020, "outing"]);
  // No trip makes a 09:00 dose (errands start at 10:00): it keeps the outing, and the plan says to bring it earlier.
  assertEquals(go("medicine", 9 * 60), ["سامي", 1020, "outing"]);
  assertEquals(go("medicine", null), ["سامي", 1020, "outing"]);
  // Bread has no dose: it keeps riding the outing.
  assertEquals(go("other", 14 * 60), ["سامي", 1020, "outing"]);
});
