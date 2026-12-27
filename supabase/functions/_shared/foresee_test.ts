import { assertEquals } from "jsr:@std/assert@1";
import { foresee, Series } from "./foresee.ts";

Deno.test("empty input returns empty array", () => {
  const result = foresee([], 10);
  assertEquals(result, []);
});

Deno.test("series with fewer than 3 points are skipped", () => {
  const series: Series[] = [
    {
      key: "a",
      label: "A",
      points: [{ day: 0, value: 100 }, { day: 1, value: 90 }],
    },
  ];
  const result = foresee(series, 10);
  assertEquals(result, []);
});

Deno.test("rising series is skipped", () => {
  const series: Series[] = [
    {
      key: "b",
      label: "B",
      points: [
        { day: 0, value: 50 },
        { day: 1, value: 60 },
        { day: 2, value: 70 },
      ],
    },
  ];
  const result = foresee(series, 10);
  assertEquals(result, []);
});

Deno.test("perfect decreasing line produces correct forecast", () => {
  const series: Series[] = [
    {
      key: "c",
      label: "C",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 90 },
        { day: 2, value: 80 },
      ],
    },
  ];
  const result = foresee(series, 20);
  assertEquals(result.length, 1);
  const f = result[0];
  assertEquals(f.key, "c");
  assertEquals(f.label, "C");
  assertEquals(f.perDay, 10);
  assertEquals(f.daysLeft, 8); // floor(80/10)
  // confidence = 1 * (3/7) ≈ 0.4286 -> rounded 0.43
  assertEquals(f.confidence, 0.43);
});

Deno.test("unsorted input is handled correctly", () => {
  const series: Series[] = [
    {
      key: "d",
      label: "D",
      points: [
        { day: 2, value: 80 },
        { day: 0, value: 100 },
        { day: 1, value: 90 },
      ],
    },
  ];
  const result = foresee(series, 20);
  assertEquals(result.length, 1);
  const f = result[0];
  assertEquals(f.perDay, 10);
  assertEquals(f.daysLeft, 8);
});

Deno.test("forecast beyond horizon is skipped", () => {
  const series: Series[] = [
    {
      key: "e",
      label: "E",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 90 },
        { day: 2, value: 80 },
      ],
    },
  ];
  const result = foresee(series, 5); // horizon less than daysLeft (8)
  assertEquals(result, []);
});

Deno.test("low R² series is skipped", () => {
  const series: Series[] = [
    {
      key: "f",
      label: "F",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 10 },
        { day: 2, value: 95 }, // falling overall but very noisy (low R²)
      ],
    },
  ];
  const result = foresee(series, 200);
  assertEquals(result, []);
});

Deno.test("multiple forecasts are sorted by daysLeft then key", () => {
  const series: Series[] = [
    {
      key: "z",
      label: "Z",
      points: [
        { day: 0, value: 30 },
        { day: 1, value: 20 },
        { day: 2, value: 10 },
      ],
    },
    {
      key: "a",
      label: "A",
      points: [
        { day: 0, value: 100 },
        { day: 1, value: 80 },
        { day: 2, value: 60 },
      ],
    },
  ];
  const result = foresee(series, 20);
  assertEquals(result.length, 2);
  // first forecast: series a: slope -20, perDay 20, last 60 => daysLeft 3
  // second forecast: series z: slope -10, perDay 10, last 10 => daysLeft 1
  // Sorted by daysLeft asc => z first, then a
  assertEquals(result[0].key, "z");
  assertEquals(result[0].daysLeft, 1);
  assertEquals(result[1].key, "a");
  assertEquals(result[1].daysLeft, 3);
});
