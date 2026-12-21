import { assertEquals } from "jsr:@std/assert@1";
import { factFreshness, labelAr } from "./factFreshness.ts";

Deno.test("same day fresh 0", () => {
  const result = factFreshness(
    "2024-01-01T00:00:00Z",
    "2024-01-01T23:59:59Z",
    7,
  );
  assertEquals(result, { ageDays: 0, label: "fresh" });
});

Deno.test("exactly freshDays fresh", () => {
  const result = factFreshness(
    "2024-01-01T00:00:00Z",
    "2024-01-08T00:00:00Z",
    7,
  );
  assertEquals(result, { ageDays: 7, label: "fresh" });
});

Deno.test("freshDays+1 aging", () => {
  const result = factFreshness(
    "2024-01-01T00:00:00Z",
    "2024-01-09T00:00:00Z",
    7,
  );
  assertEquals(result, { ageDays: 8, label: "aging" });
});

Deno.test("3x aging", () => {
  const result = factFreshness(
    "2024-01-01T00:00:00Z",
    "2024-01-22T00:00:00Z",
    7,
  );
  assertEquals(result, { ageDays: 21, label: "aging" });
});

Deno.test("3x+1 stale", () => {
  const result = factFreshness(
    "2024-01-01T00:00:00Z",
    "2024-01-23T00:00:00Z",
    7,
  );
  assertEquals(result, { ageDays: 22, label: "stale" });
});

Deno.test("future 0 fresh", () => {
  const result = factFreshness(
    "2024-01-10T00:00:00Z",
    "2024-01-01T00:00:00Z",
    7,
  );
  assertEquals(result, { ageDays: 0, label: "fresh" });
});

Deno.test("null unknown", () => {
  const result = factFreshness(null, "2024-01-01T00:00:00Z", 7);
  assertEquals(result, { ageDays: null, label: "unknown" });
});

Deno.test("garbage unknown", () => {
  const result = factFreshness("not-a-date", "2024-01-01T00:00:00Z", 7);
  assertEquals(result, { ageDays: null, label: "unknown" });
});

Deno.test("freshDays 0 unknown", () => {
  const result = factFreshness(
    "2024-01-01T00:00:00Z",
    "2024-01-01T00:00:00Z",
    0,
  );
  assertEquals(result, { ageDays: null, label: "unknown" });
});

Deno.test("labelAr all four", () => {
  assertEquals(labelAr("fresh"), "محدث");
  assertEquals(labelAr("aging"), "من فترة");
  assertEquals(labelAr("stale"), "قديم، اتأكد");
  assertEquals(labelAr("unknown"), "مش معروف إمتى");
});
