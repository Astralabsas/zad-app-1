import { assertEquals } from "jsr:@std/assert@1";
import { travelKit, Med } from "./travelKit.ts";

Deno.test("empty meds array", () => {
  const result = travelKit([], 5);
  assertEquals(result, {
    lines: [],
    summary: "مفيش أدوية محتاجة تحضير.",
  });
});

Deno.test("enough units for trip", () => {
  const meds: Med[] = [
    { name: "Panadol", owner: "Zad", dosesPerDay: 2, unitsLeft: 20, cold: false },
  ];
  const result = travelKit(meds, 5);
  assertEquals(result, {
    lines: [
      { name: "Panadol", owner: "Zad", need: 14, short: 0, note: null },
    ],
    summary: "كل الأدوية كفاية للرحلة.",
  });
});

Deno.test("short units with ceil on fractional doses", () => {
  const meds: Med[] = [
    { name: "Aspirin", owner: null, dosesPerDay: 1.5, unitsLeft: 5, cold: false },
  ];
  // need = ceil(1.5 * (3 + 2)) = ceil(7.5) = 8. short = 8 - 5 = 3.
  const result = travelKit(meds, 3);
  assertEquals(result, {
    lines: [
      { name: "Aspirin", owner: null, need: 8, short: 3, note: null },
    ],
    summary: "١ أدوية محتاجة تتجاب قبل السفر.",
  });
});

Deno.test("cold note attached when cold is true", () => {
  const meds: Med[] = [
    { name: "Insulin", owner: "Mom", dosesPerDay: 1, unitsLeft: 10, cold: true },
  ];
  const result = travelKit(meds, 5);
  assertEquals(result, {
    lines: [
      { name: "Insulin", owner: "Mom", need: 7, short: 0, note: "محتاج شنطة تبريد" },
    ],
    summary: "كل الأدوية كفاية للرحلة.",
  });
});

Deno.test("lines sorted by short desc, then name asc", () => {
  const meds: Med[] = [
    { name: "Gamma", owner: null, dosesPerDay: 2, unitsLeft: 5, cold: false }, // need: 14, short: 9
    { name: "Alpha", owner: null, dosesPerDay: 3, unitsLeft: 5, cold: false }, // need: 21, short: 16
    { name: "Beta", owner: null, dosesPerDay: 2, unitsLeft: 5, cold: false },  // need: 14, short: 9
  ];
  const result = travelKit(meds, 5);
  assertEquals(result.lines.map((l) => l.name), ["Alpha", "Beta", "Gamma"]);
});

Deno.test("dosesPerDay 0 or negative skipped", () => {
  const meds: Med[] = [
    { name: "ZeroDose", owner: null, dosesPerDay: 0, unitsLeft: 10, cold: false },
    { name: "NegativeDose", owner: null, dosesPerDay: -1, unitsLeft: 10, cold: false },
  ];
  const result = travelKit(meds, 5);
  assertEquals(result, {
    lines: [],
    summary: "مفيش أدوية محتاجة تحضير.",
  });
});

Deno.test("tripDays less than 1 treated as 1", () => {
  const meds: Med[] = [
    { name: "Vitamin C", owner: null, dosesPerDay: 1, unitsLeft: 0, cold: false },
  ];
  // tripDays = 0 treated as 1 -> need = ceil(1 * (1 + 2)) = 3
  const resultZero = travelKit(meds, 0);
  assertEquals(resultZero.lines[0].need, 3);

  const resultNegative = travelKit(meds, -5);
  assertEquals(resultNegative.lines[0].need, 3);
});

Deno.test("Arabic-Indic digits in summary string", () => {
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
