import { assertEquals } from "jsr:@std/assert";
import { confidenceOf, confidenceLine } from "./confidence.ts";

Deno.test("confidenceOf - levels and boundaries", () => {
  // One per level
  assertEquals(confidenceOf({ count: 4, lastSeenDays: 10, source: "" }), "high");
  assertEquals(confidenceOf({ count: 2, lastSeenDays: 40, source: "" }), "medium");
  assertEquals(confidenceOf({ count: 1, lastSeenDays: 10, source: "" }), "low");

  // Boundaries
  assertEquals(confidenceOf({ count: 3, lastSeenDays: 30, source: "" }), "high");
  assertEquals(confidenceOf({ count: 3, lastSeenDays: 31, source: "" }), "medium");
  assertEquals(confidenceOf({ count: 1, lastSeenDays: 7, source: "" }), "medium");
  assertEquals(confidenceOf({ count: 1, lastSeenDays: 8, source: "" }), "low");
});

Deno.test("confidenceOf - invalid inputs", () => {
  assertEquals(confidenceOf({ count: NaN, lastSeenDays: 1, source: "" }), "low");
  assertEquals(confidenceOf({ count: 3, lastSeenDays: NaN, source: "" }), "low");
  assertEquals(confidenceOf({ count: -1, lastSeenDays: 1, source: "" }), "low");
});

Deno.test("confidenceLine - formatting", () => {
  // Empty source
  assertEquals(confidenceLine({ count: 3, lastSeenDays: 1, source: "" }), "متأكد");
  assertEquals(confidenceLine({ count: 3, lastSeenDays: 1, source: "   " }), "متأكد");

  // With source
  assertEquals(
    confidenceLine({ count: 3, lastSeenDays: 1, source: "Manual" }),
    "متأكد · المصدر: Manual"
  );
  assertEquals(
    confidenceLine({ count: 1, lastSeenDays: 7, source: "  System  " }),
    "غالباً · المصدر: System"
  );
  assertEquals(
    confidenceLine({ count: 1, lastSeenDays: 10, source: "User" }),
    "مش متأكد · المصدر: User"
  );
});
