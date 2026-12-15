import { assertEquals } from "jsr:@std/assert@1";
import { crowdPattern, type Obs } from "./crowdPattern.ts";

Deno.test("empty input returns empty array", () => {
  assertEquals(crowdPattern([]), []);
});

Deno.test("2 households dropped", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 10 },
    { householdId: "h2", key: "k", value: 20 },
  ];
  assertEquals(crowdPattern(obs), []);
});

Deno.test("minHouseholds 1 still needs 3", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 10 },
    { householdId: "h2", key: "k", value: 20 },
  ];
  assertEquals(crowdPattern(obs, 1), []);
});

Deno.test("per-household averaging", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 10 },
    { householdId: "h1", key: "k", value: 20 },
    { householdId: "h2", key: "k", value: 30 },
    { householdId: "h3", key: "k", value: 40 },
  ];
  // h1 avg = 15, h2 avg = 30, h3 avg = 40
  // sorted: [15, 30, 40]
  // median (p=0.5): idx = 0.5 * 2 = 1 -> 30
  // p25 (p=0.25): idx = 0.25 * 2 = 0.5 -> 15 + (30-15)*0.5 = 22.5
  // p75 (p=0.75): idx = 0.75 * 2 = 1.5 -> 30 + (40-30)*0.5 = 35
  const res = crowdPattern(obs);
  assertEquals(res.length, 1);
  assertEquals(res[0].key, "k");
  assertEquals(res[0].households, 3);
  assertEquals(res[0].median, 30);
  assertEquals(res[0].p25, 22.5);
  assertEquals(res[0].p75, 35);
});

Deno.test("percentiles exact", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 1 },
    { householdId: "h2", key: "k", value: 2 },
    { householdId: "h3", key: "k", value: 3 },
    { householdId: "h4", key: "k", value: 4 },
  ];
  // sorted: [1, 2, 3, 4]
  // median (p=0.5): idx = 0.5 * 3 = 1.5 -> 2 + (3-2)*0.5 = 2.5
  // p25 (p=0.25): idx = 0.25 * 3 = 0.75 -> 1 + (2-1)*0.75 = 1.75
  // p75 (p=0.75): idx = 0.75 * 3 = 2.25 -> 3 + (4-3)*0.25 = 3.25
  const res = crowdPattern(obs);
  assertEquals(res.length, 1);
  assertEquals(res[0].median, 2.5);
  assertEquals(res[0].p25, 1.75);
  assertEquals(res[0].p75, 3.25);
});

Deno.test("bad values ignored", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: NaN },
    { householdId: "h1", key: "k", value: 10 },
    { householdId: "h2", key: "k", value: Infinity },
    { householdId: "h2", key: "k", value: 20 },
    { householdId: "h3", key: "k", value: -Infinity },
    { householdId: "h3", key: "k", value: 30 },
    { householdId: "", key: "k", value: 100 },
    { householdId: "h4", key: "", value: 100 },
  ];
  // h1: [10], h2: [20], h3: [30]
  // sorted: [10, 20, 30]
  // median: 20, p25: 15, p75: 25
  const res = crowdPattern(obs);
  assertEquals(res.length, 1);
  assertEquals(res[0].households, 3);
  assertEquals(res[0].median, 20);
  assertEquals(res[0].p25, 15);
  assertEquals(res[0].p75, 25);
});

Deno.test("no householdId in output", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 1 },
    { householdId: "h2", key: "k", value: 2 },
    { householdId: "h3", key: "k", value: 3 },
  ];
  const res = crowdPattern(obs);
  assertEquals(res.length, 1);
  const keys = Object.keys(res[0]);
  assertEquals(keys.includes("householdId"), false);
  assertEquals(keys.sort(), ["households", "key", "median", "p25", "p75"]);
});

Deno.test("sort by households desc then key asc", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "b", value: 1 },
    { householdId: "h2", key: "b", value: 2 },
    { householdId: "h3", key: "b", value: 3 },
    { householdId: "h1", key: "a", value: 1 },
    { householdId: "h2", key: "a", value: 2 },
    { householdId: "h3", key: "a", value: 3 },
    { householdId: "h4", key: "a", value: 4 },
    { householdId: "h1", key: "c", value: 1 },
    { householdId: "h2", key: "c", value: 2 },
    { householdId: "h3", key: "c", value: 3 },
  ];
  // a: 4 households, b: 3 households, c: 3 households
  // sort: a (4), then b and c (both 3) sorted by key asc: b, c
  const res = crowdPattern(obs);
  assertEquals(res.length, 3);
  assertEquals(res[0].key, "a");
  assertEquals(res[0].households, 4);
  assertEquals(res[1].key, "b");
  assertEquals(res[1].households, 3);
  assertEquals(res[2].key, "c");
  assertEquals(res[2].households, 3);
});
