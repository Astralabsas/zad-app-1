import { assertEquals } from "jsr:@std/assert@1";
import { priorityPlan, type FamilyEvent } from "./priorityPlan.ts";

function makeEvent(
  id: string,
  title: string,
  person: string,
  kind: FamilyEvent["kind"],
  start: string,
  end: string,
  movable: boolean,
): FamilyEvent {
  return { id, title, person, kind, start, end, movable };
}

Deno.test("no events", () => {
  const plan = priorityPlan([]);
  assertEquals(plan.clashes, []);
  assertEquals(plan.keep, []);
  assertEquals(plan.move, []);
  assertEquals(plan.summary, "مفيش تعارض.");
});

Deno.test("touching end==start not overlap", () => {
  const ev1 = makeEvent("a", "A", "p1", "medicine", "2023-01-01T10:00:00Z", "2023-01-01T11:00:00Z", true);
  const ev2 = makeEvent("b", "B", "p1", "health", "2023-01-01T11:00:00Z", "2023-01-01T12:00:00Z", true);
  const plan = priorityPlan([ev1, ev2]);
  assertEquals(plan.clashes, []);
  assertEquals(plan.summary, "مفيش تعارض.");
});

Deno.test("same person overlap medicine beats school", () => {
  const ev1 = makeEvent("a", "دواء", "p1", "medicine", "2023-01-01T09:00:00Z", "2023-01-01T10:00:00Z", true);
  const ev2 = makeEvent("b", "مدرسة", "p1", "school", "2023-01-01T09:30:00Z", "2023-01-01T10:30:00Z", true);
  const plan = priorityPlan([ev1, ev2]);
  assertEquals(plan.clashes, [["a","b"]]);
  assertEquals(plan.move, [{ id: "b", reason: "دواء أهم" }]);
  assertEquals(plan.summary, "١ تعارض، هنأجل ١.");
});

Deno.test("different persons both movable not a clash", () => {
  const ev1 = makeEvent("a", "A", "p1", "food", "2023-01-01T09:00:00Z", "2023-01-01T10:00:00Z", true);
  const ev2 = makeEvent("b", "B", "p2", "food", "2023-01-01T09:30:00Z", "2023-01-01T10:30:00Z", true);
  const plan = priorityPlan([ev1, ev2]);
  assertEquals(plan.clashes, []);
});

Deno.test("both not movable clash, no move", () => {
  const ev1 = makeEvent("a", "A", "p1", "home", "2023-01-01T09:00:00Z", "2023-01-01T10:00:00Z", false);
  const ev2 = makeEvent("b", "B", "p1", "other", "2023-01-01T09:30:00Z", "2023-01-01T10:30:00Z", false);
  const plan = priorityPlan([ev1, ev2]);
  assertEquals(plan.clashes, [["a","b"]]);
  assertEquals(plan.move, []);
  assertEquals(plan.summary, "١ تعارض، ومحتاج قرارك.");
});

Deno.test("loser not movable makes winner move", () => {
  const ev1 = makeEvent("a", "A", "p1", "medicine", "2023-01-01T09:00:00Z", "2023-01-01T10:00:00Z", true);
  const ev2 = makeEvent("b", "B", "p1", "health", "2023-01-01T09:30:00Z", "2023-01-01T10:30:00Z", false);
  const plan = priorityPlan([ev1, ev2]);
  assertEquals(plan.clashes, [["a","b"]]);
  assertEquals(plan.move, [{ id: "a", reason: "A مايتأجلش" }]);
  assertEquals(plan.summary, "١ تعارض، هنأجل ١.");
});

Deno.test("three-way clash where moved event stops further clashes", () => {
  const ev1 = makeEvent("a", "دواء", "p1", "medicine", "2023-01-01T09:00:00Z", "2023-01-01T10:00:00Z", true);
  const ev2 = makeEvent("b", "مدرسة", "p1", "school", "2023-01-01T09:30:00Z", "2023-01-01T10:30:00Z", true);
  const ev3 = makeEvent("c", "صحة", "p1", "health", "2023-01-01T09:45:00Z", "2023-01-01T10:45:00Z", true);
  const plan = priorityPlan([ev1, ev2, ev3]);
  // clashes: a-b, a-c, b-c (sorted)
  assertEquals(plan.clashes, [["a","b"],["a","c"],["b","c"]]);
  // a beats both, so b and c move; first clash a-b moves b, then a-c moves c
  assertEquals(plan.move.map(m=>m.id), ["b","c"]);
  assertEquals(plan.summary, "٣ تعارض، هنأجل ٢.");
});

Deno.test("Arabic-Indic digits in summary", () => {
  const ev1 = makeEvent("a", "A", "p1", "food", "2023-01-01T09:00:00Z", "2023-01-01T10:00:00Z", false);
  const ev2 = makeEvent("b", "B", "p2", "food", "2023-01-01T09:30:00Z", "2023-01-01T10:30:00Z", false);
  const plan = priorityPlan([ev1, ev2]);
  assertEquals(plan.summary, "١ تعارض، ومحتاج قرارك.");
});
