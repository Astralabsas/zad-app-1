import { assert, assertEquals } from "jsr:@std/assert@1";
import type { Home } from "./familyDayNeeds.ts";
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
