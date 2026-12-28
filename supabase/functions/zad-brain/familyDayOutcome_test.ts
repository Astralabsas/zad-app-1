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
  assertEquals(cleared.didLast("errand"), SAMI);
});

Deno.test("agreed or unanswered is nothing, and a medicine no does not touch errands", () => {
  const agreed = outcomesOf([errand(SAMI, 20, { status: "accepted" }), errand(SAMI, 21, { status: "done" }), errand(SAMI, 22, { status: "expired" })]);
  assertEquals(agreed.didLast("errand"), null);
  assert(!agreed.heldBack(SAMI, "errand"));
  const med = { payload: { message: "دوا الضغط" } };
  const o = outcomesOf([errand(SAMI, 20, med), errand(SAMI, 21, med)]);
  assert(o.heldBack(SAMI, "medicine"));
  assert(!o.heldBack(SAMI, "errand"));
});

Deno.test("asks: an answer that says no, and notes that did or cannot", () => {
  const ask = (day: number, payload: OutcomeRow["payload"]): OutcomeRow => ({
    handoff_kind: "agent_ask", to_user_id: SAMI, status: "done", done_at: null, created_at: at(day), payload,
  });
  const cant = ask(21, { question: "تجيب العيش؟", notes: [{ by: SAMI, name: "سامي", at: at(21), did: "مقدرش", cant: [0] }] });
  assert(outcomesOf([ask(20, { question: "تجيب العيش؟", answer: "لا مش هقدر" }), cant]).heldBack(SAMI, "errand"));
  const did = ask(22, { question: "تجيب العيش؟", notes: [{ by: HUDA, name: "هدى", at: at(22), did: "جبته", parts: [0] }] });
  assertEquals(outcomesOf([cant, did]).didLast("errand"), HUDA);
});

Deno.test("a read error is no outcomes", async () => {
  const home = { members: [{ userId: SAMI, memberId: "m", memberKind: "parent", role: "admin", birthYear: null, childMode: false }] } as unknown as Home;
  const sb = { from: () => { throw new Error("down"); } };
  // deno-lint-ignore no-explicit-any
  const o = await loadOutcomes(sb as any, home, "fam");
  assertEquals(o.didLast("errand"), null);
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

Deno.test("who did it last wins a tie, said on the good side only", () => {
  assertEquals(plan([done(HUDA, 20)]).fairReason, "هدى اللي عمل المشوار ده آخر مرة");
  const e = plan([done(HUDA, 20)], "medicine");
  assertEquals(e.who?.alias, "سامي"); // an errand done says nothing about medicine
  // The week's load still comes before last time.
  assertEquals(plan([done(HUDA, 20)], "other", new Map([[HUDA, 2]])).who?.alias, "سامي");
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
