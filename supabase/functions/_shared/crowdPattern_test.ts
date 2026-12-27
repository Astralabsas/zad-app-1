import { assertEquals } from "jsr:@std/assert@1";
import { crowdPattern, type Obs, type Pattern } from "./crowdPattern.ts";

function run(obs: Obs[], minHouseholds = 3): Pattern[] {
  return crowdPattern(obs, minHouseholds);
}

Deno.test("empty input returns empty array", () => {
  assertEquals(run([]), []);
});

Deno.test("fewer than min households are dropped", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 10 },
    { householdId: "h2", key: "k", value: 20 },
  ];
  assertEquals(run(obs, 3), []);
});

Deno.test("minHouseholds less than 3 is treated as 3", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 5 },
    { householdId: "h2", key: "k", value: 15 },
    { householdId: "h3", key: "k", value: 25 },
  ];
  // ask for minHouseholds = 1, should still require 3
  assertEquals(run(obs, 1).length, 1);
});

Deno.test("per-household averaging works", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 10 },
    { householdId: "h1", key: "k", value: 20 }, // avg 15
    { householdId: "h2", key: "k", value: 30 }, // avg 30
    { householdId: "h3", key: "k", value: 40 }, // avg 40
  ];
  const res = run(obs);
  assertEquals(res[0].key, "k");
  assertEquals(res[0].households, 3);
  // sorted averages: [15,30,40] median 30, p25 22.5, p75 35
  assertEquals(res[0].median, 30);
  assertEquals(res[0].p25, 22.5);
  assertEquals(res[0].p75, 35);
});

Deno.test("percentiles use linear interpolation", () => {
  const obs: Obs[] = [
    { householdId: "h1", key: "k", value: 0 },
    { householdId: "h2", key: "k", value: 100 },
    { householdId: "h3", key: "k", value: 200 },
    { householdId: "h4", key: "k", value: 300 },
    { householdId: "h5", key: "k", value: 400 },
  ];
  const res = run(obs);
  // averages are the values themselves, sorted 0,100,200,300,400
  // n=5, idx for p25 = 0.25*4=1 => value 100
  // p75 idx = 0.75*4=3 => value 300
  // median idx = 0.5*4=2 => 200
  assertEquals(res[0].median, 200);
  assertEquals(res[0].p25, 100);
  assertEquals(res[0].p75, 300);
});

Deno.test("ignores non-finite values and empty strings", () => {
  const obs: Obs[] = [
    { householdId: "", key: "k", value: 10 },
    { householdId: "h1", key: "", value: 20 },
    { householdId: "h1", key: "k", value: NaN },
    { householdId: "h2", key: "k", value: Infinity },
    { householdId: "h1", key: "k", value: 30 },
    { householdId: "h2", key: "k", value: 40 },
    { householdId: "h3", key: "k", value: 50 },
  ];
  const res = run(obs);
  // valid households h1 (30), h2 (40), h3 (50)
  assertEquals(res[0].households, 3);
  assertEquals(res[0].median, 40);
});

Deno.test("output does not contain householdId and is sorted", () => {
  const obs: Obs[] = [
    { householdId: "a", key: "b", value: 1 },
    { householdId: "b", key: "b", value: 2 },
    { householdId: "c", key: "b", value: 3 },
    { householdId: "a", key: "a", value: 10 },
    { householdId: "b", key: "a", value: 20 },
    { householdId: "c", key: "a", value: 30 },
  ];
  const res = run(obs);
  // both keys have 3 households, sort by key asc => "a" then "b"
  assertEquals(res.map((p) => p.key), ["a", "b"]);
  // ensure no householdId property
  // @ts-ignore
  assertEquals("householdId" in res[0], false);
});
