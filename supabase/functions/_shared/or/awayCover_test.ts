import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { type AwayCoverInput, type Duty, type Helper, dutiesBackNow, planAwayCover } from "./awayCover.ts";

const FROM = "2026-12-20T00:00:00Z";
const UNTIL = "2026-12-22T00:00:00Z";

function duty(id: string, dueIso: string, kind: Duty["kind"] = "chore", minutes = 10): Duty {
  return { id, title: id, kind, minutes, dueIso };
}

function adult(id: string, freeMinutes: number, canDrive = false): Helper {
  return { id, name: id, isMinor: false, canDrive, freeMinutes };
}

Deno.test("duties outside the window are ignored, including a +02:00 offset", () => {
  const plan = planAwayCover({
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [
      duty("early", "2026-12-20T01:30:00+02:00"), // 2026-12-19T23:30Z, before the window
      duty("in", "2026-12-21T09:00:00Z"),
      duty("until", UNTIL), // end is exclusive
    ],
    helpers: [adult("a", 60)],
  });
  assertEquals(plan, {
    assignments: [{ dutyId: "in", helperId: "a", returnsAtIso: UNTIL }],
    uncovered: [],
  });
});

Deno.test("a minor gets a chore but never medicine", () => {
  const plan = planAwayCover({
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [
      duty("med", "2026-12-21T08:00:00Z", "medicine_follow_up"),
      duty("chore", "2026-12-21T09:00:00Z"),
    ],
    helpers: [{ id: "kid", name: "kid", isMinor: true, canDrive: true, freeMinutes: 60 }],
  });
  assertEquals(plan, {
    assignments: [{ dutyId: "chore", helperId: "kid", returnsAtIso: UNTIL }],
    uncovered: [{ dutyId: "med", reason: "no_one_allowed" }],
  });
});

Deno.test("an errand without a driver is no_one_allowed", () => {
  const plan = planAwayCover({
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [duty("errand", "2026-12-21T09:00:00Z", "errand")],
    helpers: [adult("a", 60, false)],
  });
  assertEquals(plan, {
    assignments: [],
    uncovered: [{ dutyId: "errand", reason: "no_one_allowed" }],
  });
});

Deno.test("chores balance across two helpers", () => {
  const plan = planAwayCover({
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [
      duty("c1", "2026-12-21T08:00:00Z", "chore", 30),
      duty("c2", "2026-12-21T09:00:00Z", "chore", 20),
      duty("c3", "2026-12-21T10:00:00Z", "chore", 20),
    ],
    helpers: [adult("a", 60), adult("b", 60)],
  });
  assertEquals(plan, {
    assignments: [
      { dutyId: "c1", helperId: "a", returnsAtIso: UNTIL },
      { dutyId: "c2", helperId: "b", returnsAtIso: UNTIL },
      { dutyId: "c3", helperId: "b", returnsAtIso: UNTIL },
    ],
    uncovered: [],
  });
});

Deno.test("a duty no allowed helper has time for is no_time", () => {
  const plan = planAwayCover({
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [duty("big", "2026-12-21T09:00:00Z", "chore", 30)],
    helpers: [adult("a", 25)],
  });
  assertEquals(plan, {
    assignments: [],
    uncovered: [{ dutyId: "big", reason: "no_time" }],
  });
});

Deno.test("dutiesBackNow returns duties before and at the return moment", () => {
  const assignments = [
    { dutyId: "x", helperId: "a", returnsAtIso: UNTIL },
    { dutyId: "y", helperId: "b", returnsAtIso: UNTIL },
  ];
  assertEquals(dutiesBackNow(assignments, "2026-12-21T23:59:59Z"), []);
  assertEquals(dutiesBackNow(assignments, UNTIL), ["x", "y"]);
});

Deno.test("invalid dates and minutes throw RangeError", () => {
  const ok: AwayCoverInput = {
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [duty("d", "2026-12-21T09:00:00Z")],
    helpers: [adult("a", 60)],
  };
  assertThrows(() => planAwayCover({ ...ok, awayFromIso: "not a date" }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, awayUntilIso: "nope" }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, awayUntilIso: FROM }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, awayUntilIso: "2026-12-19T00:00:00Z" }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, duties: [duty("d", "garbage")] }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, duties: [duty("d", "2026-12-21T09:00:00Z", "chore", -5)] }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, duties: [duty("d", "2026-12-21T09:00:00Z", "chore", Infinity)] }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, helpers: [adult("a", -1)] }), RangeError);
  assertThrows(() => planAwayCover({ ...ok, helpers: [adult("a", NaN)] }), RangeError);
  assertThrows(() => dutiesBackNow([], "not a date"), RangeError);
});

Deno.test("planAwayCover does not mutate its input", () => {
  const input: AwayCoverInput = {
    awayFromIso: FROM,
    awayUntilIso: UNTIL,
    duties: [duty("c2", "2026-12-21T10:00:00Z"), duty("c1", "2026-12-21T08:00:00Z")],
    helpers: [adult("b", 60), adult("a", 60)],
  };
  const before = structuredClone(input);
  planAwayCover(input);
  assertEquals(input, before);
});
