// 3.5 حارس الكلام عن الناس.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { assumesAbsentPeople, householdFact, householdFactRule } from "./householdFact.ts";
import { weatherAlert } from "./weather.ts";
import { driftAlert } from "./weatherDrift.ts";

Deno.test("householdFact: a single adult has no kids and no spouse, and the prompt line says so", () => {
  const f = householdFact({ kidsCount: null, householdSize: 1, householdRole: null, familyRoles: [], memberKinds: ["self"] });
  assertEquals([f.kids, f.spouse], [false, false]);
  assertStringIncludes(f.line, "فرد واحد");
  assertStringIncludes(f.line, "مفيش أطفال");
  assertStringIncludes(f.line, "مفيش زوج/زوجة");
  const rule = householdFactRule(f);
  assertStringIncludes(rule, "ماتفترضش أفراد مش في السجل");
  assertStringIncludes(rule, "اسأل");
  assertEquals(householdFactRule(null), "");
});

Deno.test("householdFact: a child or a spouse in any source opens the words", () => {
  assert(householdFact({ kidsCount: 2 }).kids);
  assert(householdFact({ familyRoles: ["admin", "child"] }).kids);
  assert(householdFact({ memberKinds: ["self", "child"] }).kids);
  assert(householdFact({ householdRole: "wife" }).spouse);
  assert(householdFact({ familyRoles: ["husband"] }).spouse);
  const f = householdFact({ kidsCount: 1, householdRole: "husband", householdSize: 3 });
  assertStringIncludes(f.line, "أكتر من فرد");
  assertStringIncludes(f.line, "فيه أطفال مسجّلين");
  assertEquals(assumesAbsentPeople("دفّي ولادك ومراتك", f), false);
});

Deno.test("assumesAbsentPeople: catches kid and spouse words only when the person is absent", () => {
  const solo = { kids: false, spouse: false };
  for (const t of ["دفّي العيال", "خد ولادك", "كلم مراتك", "جوزك وصل", "الأولاد في المدرسة"]) assert(assumesAbsentPeople(t, solo), t);
  assert(!assumesAbsentPeople("دفّي البيت كويس", solo));
  assert(!assumesAbsentPeople("خد ولادك", { kids: true, spouse: false }));
  assert(assumesAbsentPeople("كلم مراتك", { kids: true, spouse: false }));
});

Deno.test("templated weather texts never assume kids or a spouse for a single-adult household", () => {
  const solo = householdFact({ householdSize: 1 });
  const day = (over: Record<string, number>) => ({ date: "2026-12-09", code: 1, label: "", max: 20, min: 12, rain_mm: 0, wind_kmh: 5, ...over });
  for (const d of [day({ code: 95 }), day({ rain_mm: 20 }), day({ max: 44 }), day({ min: 2 }), day({ wind_kmh: 70 })]) {
    const a = weatherAlert({ place: "إسطنبول", days: [d] } as never, "2026-12-09");
    assert(a);
    assert(!assumesAbsentPeople(a.line, solo), a.line);
  }
  const now = Date.parse("2026-12-09T12:00:00Z");
  for (const temp of [-5, 45]) {
    const hours = ["12", "13", "14", "15"].map((h) => ({ key: `2026-12-09T${h}`, temp, pct: 0 }));
    const drift = driftAlert(hours, "إسطنبول", "UTC", now);
    assert(drift);
    assert(!assumesAbsentPeople(drift.line, solo), drift.line);
  }
});
