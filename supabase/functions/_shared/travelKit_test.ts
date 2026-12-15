import { assertEquals } from "jsr:@std/assert@1";
import { travelKit, Med } from "./travelKit.ts";

Deno.test("empty meds list", () => {
  const result = travelKit([], 5);
  assertEquals(result, {
    lines: [],
    summary: "مفيش أدوية محتاجة تحضير.",
  });
});

Deno.test("enough units for all meds", () => {
  const meds: Med[] = [
    { name: "Aspirin", owner: "Ali", dosesPerDay: 1, unitsLeft: 10, cold: false },
  ];
  const result = travelKit(meds, 5);
  assertEquals(result.lines, [
    { name: "Aspirin", owner: "Ali", need: 7, short: 0, note: null },
  ]);
  assertEquals(result.summary, "كل الأدوية كفاية للرحلة.");
});

Deno.test("short units with ceil on fractional doses", () => {
  const meds: Med[] = [
    { name: "Panadol", owner: null, dosesPerDay: 1.5, unitsLeft: 5, cold: false },
  ];
  const result = travelKit(meds, 3);
  assertEquals(result.lines, [
    { name: "Panadol", owner: null, need: 8, short: 3, note: null },
  ]);
  assertEquals(result.summary, "١ أدوية محتاجة تتجاب قبل السفر.");
});

Deno.test("cold note present when cold is true", () => {
  const meds: Med[] = [
    { name: "Insulin", owner: "Mona", dosesPerDay: 2, unitsLeft: 20, cold: true },
  ];
  const result = travelKit(meds, 5);
  assertEquals(result.lines[0].note, "محتاج شنطة تبريد");
});

Deno.test("sort order: short desc, then name asc", () => {
  const meds: Med[] = [
    { name: "Z-Med", owner: null, dosesPerDay: 1, unitsLeft: 0, cold: false },
    { name: "A-Med", owner: null, dosesPerDay: 2, unitsLeft: 0, cold: false },
    { name: "B-Med", owner: null, dosesPerDay: 1, unitsLeft: 0, cold: false },
  ];
  const result = travelKit(meds, 3);
  assertEquals(result.lines.map((l) => l.name), ["A-Med", "B-Med", "Z-Med"]);
});

Deno.test("dosesPerDay <= 0 skipped", () => {
  const meds: Med[] = [
    { name: "ZeroDose", owner: null, dosesPerDay: 0, unitsLeft: 10, cold: false },
    { name: "NegDose", owner: null, dosesPerDay: -1, unitsLeft: 10, cold: false },
    { name: "ValidMed", owner: null, dosesPerDay: 1, unitsLeft: 10, cold: false },
  ];
  const result = travelKit(meds, 3);
  assertEquals(result.lines.length, 1);
  assertEquals(result.lines[0].name, "ValidMed");
});

Deno.test("tripDays < 1 treated as 1", () => {
  const meds: Med[] = [
    { name: "Vitamin", owner: null, dosesPerDay: 1, unitsLeft: 0, cold: false },
  ];
  const result0 = travelKit(meds, 0);
  assertEquals(result0.lines[0].need, 3);

  const resultNeg = travelKit(meds, -5);
  assertEquals(resultNeg.lines[0].need, 3);
});

Deno.test("Arabic-Indic digits formatting in summary", () => {
  const meds: Med[] = Array.from({ length: 12 }, (_, i) => ({
    name: `Med ${i + 1}`,
    owner: null,
    dosesPerDay: 1,
    unitsLeft: 0,
    cold: false,
  }));
  const result = travelKit(meds, 2);
  assertEquals(result.summary, "١٢ أدوية محتاجة تتجاب قبل السفر.");
});
