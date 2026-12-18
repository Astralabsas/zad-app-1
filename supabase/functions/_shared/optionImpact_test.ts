import { assertEquals } from "jsr:@std/assert@1";
import { optionImpact, type Option } from "./optionImpact.ts";

Deno.test("empty options returns empty array", () => {
  assertEquals(optionImpact([], 100), []);
});

Deno.test("single affordable option is best", () => {
  const opts: Option[] = [
    { id: "a", label: "A", cost: 10, minutesMoved: 0, peopleAffected: 0 },
  ];
  const res = optionImpact(opts, 100);
  assertEquals(res.length, 1);
  assertEquals(res[0].best, true);
  assertEquals(res[0].line, "١٠ من الميزانية، الجدول كما هو");
});

Deno.test("unaffordable option is never best", () => {
  const opts: Option[] = [
    { id: "a", label: "A", cost: 200, minutesMoved: 0, peopleAffected: 0 },
  ];
  const res = optionImpact(opts, 100);
  assertEquals(res[0].best, false);
});

Deno.test("none affordable -> no best", () => {
  const opts: Option[] = [
    { id: "a", label: "A", cost: 200, minutesMoved: 0, peopleAffected: 0 },
    { id: "b", label: "B", cost: 300, minutesMoved: 0, peopleAffected: 0 },
  ];
  const res = optionImpact(opts, 100);
  assertEquals(res.every((r) => r.best === false), true);
});

Deno.test("tie rules: lower score wins, then lower cost, then id asc", () => {
  // a: cost 10, min 0, people 0 -> score 10
  // b: cost 10, min 0, people 0 -> score 10 (tie with a, same cost, id "a" < "b")
  // c: cost 5, min 10, people 0 -> score 5 + 5 + 0 = 10 (tie, lower cost 5)
  const opts: Option[] = [
    { id: "b", label: "B", cost: 10, minutesMoved: 0, peopleAffected: 0 },
    { id: "a", label: "A", cost: 10, minutesMoved: 0, peopleAffected: 0 },
    { id: "c", label: "C", cost: 5, minutesMoved: 10, peopleAffected: 0 },
  ];
  const res = optionImpact(opts, 100);
  // c has lowest cost among ties -> best
  assertEquals(res.find((r) => r.id === "c")?.best, true);
  assertEquals(res.find((r) => r.id === "a")?.best, false);
  assertEquals(res.find((r) => r.id === "b")?.best, false);
});

Deno.test("time part edges: 0, 59, 60, 90", () => {
  const opts: Option[] = [
    { id: "t0", label: "T0", cost: 0, minutesMoved: 0, peopleAffected: 0 },
    { id: "t59", label: "T59", cost: 0, minutesMoved: 59, peopleAffected: 0 },
    { id: "t60", label: "T60", cost: 0, minutesMoved: 60, peopleAffected: 0 },
    { id: "t90", label: "T90", cost: 0, minutesMoved: 90, peopleAffected: 0 },
  ];
  const res = optionImpact(opts, 100);
  assertEquals(res[0].line, "بلا تكلفة، الجدول كما هو");
  assertEquals(res[1].line, "بلا تكلفة، تأجيل ٥٩ دقيقة");
  assertEquals(res[2].line, "بلا تكلفة، تأجيل ١ ساعة");
  assertEquals(res[3].line, "بلا تكلفة، تأجيل ٢ ساعة");
});

Deno.test("over-budget note appended", () => {
  const opts: Option[] = [
    { id: "a", label: "A", cost: 150, minutesMoved: 0, peopleAffected: 0 },
  ];
  const res = optionImpact(opts, 100);
  assertEquals(res[0].line, "١٥٠ من الميزانية (أكثر من المتبقي)، الجدول كما هو");
  assertEquals(res[0].best, false);
});

Deno.test("Arabic-Indic digits used in output", () => {
  const opts: Option[] = [
    { id: "a", label: "A", cost: 123, minutesMoved: 45, peopleAffected: 2 },
  ];
  const res = optionImpact(opts, 1000);
  // cost 123 -> ١٢٣, minutes 45 -> ٤٥
  assertEquals(res[0].line, "١٢٣ من الميزانية، تأجيل ٤٥ دقيقة");
});

Deno.test("sanitizes NaN/negative inputs and supports Infinity or NaN budgetLeft", () => {
  const opts: Option[] = [
    { id: "bad", label: "Bad", cost: NaN, minutesMoved: -15, peopleAffected: 0 },
    { id: "ok", label: "Ok", cost: 10, minutesMoved: 30, peopleAffected: 1 },
  ];
  const infRes = optionImpact(opts, Infinity);
  assertEquals(infRes[0].line, "بلا تكلفة، الجدول كما هو");
  assertEquals(infRes[0].best, true);

  const nanBudgetRes = optionImpact(opts, NaN);
  assertEquals(nanBudgetRes.every((r) => r.best === false), true);
  assertEquals(nanBudgetRes[1].line, "١٠ من الميزانية، تأجيل ٣٠ دقيقة");
});
