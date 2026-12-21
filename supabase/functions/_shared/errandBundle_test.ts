import { assertEquals } from "jsr:@std/assert@1";
import { bundleErrands, OpenErrand } from "./errandBundle.ts";

Deno.test("grouping by runner and place", () => {
  const errands: OpenErrand[] = [
    { id: "1", item: "Milk", place: "Store A", runnerId: "r1", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: "Store A", runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
    { id: "3", item: "Eggs", place: "Store B", runnerId: "r1", created_at: "2023-01-01T02:00:00Z" },
  ];

  const trips = bundleErrands(errands);
  assertEquals(trips.length, 1);
  assertEquals(trips[0].runnerId, "r1");
  assertEquals(trips[0].place, "Store A");
  assertEquals(trips[0].errandIds, ["1", "2"]);
});

Deno.test("case-insensitive place grouping", () => {
  const errands: OpenErrand[] = [
    { id: "1", item: "Milk", place: "Store A", runnerId: "r1", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: "store a", runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
  ];

  const trips = bundleErrands(errands);
  assertEquals(trips.length, 1);
  // Keep first spelling
  assertEquals(trips[0].place, "Store A");
  assertEquals(trips[0].errandIds, ["1", "2"]);
});

Deno.test("null runner or place skipped", () => {
  const errands: OpenErrand[] = [
    { id: "1", item: "Milk", place: "Store A", runnerId: null, created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: null, runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
    { id: "3", item: "Eggs", place: "   ", runnerId: "r1", created_at: "2023-01-01T02:00:00Z" },
    { id: "4", item: "Butter", place: "Store B", runnerId: "r1", created_at: "2023-01-01T03:00:00Z" },
    { id: "5", item: "Cheese", place: "Store B", runnerId: "r1", created_at: "2023-01-01T04:00:00Z" },
  ];

  const trips = bundleErrands(errands);
  assertEquals(trips.length, 1);
  assertEquals(trips[0].runnerId, "r1");
  assertEquals(trips[0].place, "Store B");
  assertEquals(trips[0].errandIds, ["4", "5"]);
});

Deno.test("minSize filter", () => {
  const errands: OpenErrand[] = [
    { id: "1", item: "Milk", place: "Store A", runnerId: "r1", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: "Store A", runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
    { id: "3", item: "Eggs", place: "Store B", runnerId: "r1", created_at: "2023-01-01T02:00:00Z" },
  ];

  // Default minSize is 2
  const tripsDefault = bundleErrands(errands);
  assertEquals(tripsDefault.length, 1);
  assertEquals(tripsDefault[0].place, "Store A");

  // minSize 3
  const tripsMin3 = bundleErrands(errands, 3);
  assertEquals(tripsMin3.length, 0);

  // minSize 1
  const tripsMin1 = bundleErrands(errands, 1);
  assertEquals(tripsMin1.length, 2);
});

Deno.test("order of ids by created_at", () => {
  const errands: OpenErrand[] = [
    { id: "3", item: "Eggs", place: "Store A", runnerId: "r1", created_at: "2023-01-01T02:00:00Z" },
    { id: "1", item: "Milk", place: "Store A", runnerId: "r1", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: "Store A", runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
  ];

  const trips = bundleErrands(errands);
  assertEquals(trips[0].errandIds, ["1", "2", "3"]);
});

Deno.test("output order by size desc then place asc", () => {
  const errands: OpenErrand[] = [
    // Group 1: r1, Store B (2 items)
    { id: "1", item: "Milk", place: "Store B", runnerId: "r1", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: "Store B", runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
    // Group 2: r1, Store A (3 items)
    { id: "3", item: "Eggs", place: "Store A", runnerId: "r1", created_at: "2023-01-01T02:00:00Z" },
    { id: "4", item: "Butter", place: "Store A", runnerId: "r1", created_at: "2023-01-01T03:00:00Z" },
    { id: "5", item: "Cheese", place: "Store A", runnerId: "r1", created_at: "2023-01-01T04:00:00Z" },
    // Group 3: r2, Store C (2 items)
    { id: "6", item: "Jam", place: "Store C", runnerId: "r2", created_at: "2023-01-01T05:00:00Z" },
    { id: "7", item: "Honey", place: "Store C", runnerId: "r2", created_at: "2023-01-01T06:00:00Z" },
  ];

  const trips = bundleErrands(errands);
  assertEquals(trips.length, 3);
  
  // Size 3 first
  assertEquals(trips[0].place, "Store A");
  assertEquals(trips[0].errandIds.length, 3);
  
  // Then size 2, sorted by place: Store B, Store C
  assertEquals(trips[1].place, "Store B");
  assertEquals(trips[1].errandIds.length, 2);
  assertEquals(trips[2].place, "Store C");
  assertEquals(trips[2].errandIds.length, 2);
});

Deno.test("line text exactly", () => {
  const errands: OpenErrand[] = [
    { id: "1", item: "Milk", place: "Store A", runnerId: "r1", created_at: "2023-01-01T00:00:00Z" },
    { id: "2", item: "Bread", place: "Store A", runnerId: "r1", created_at: "2023-01-01T01:00:00Z" },
  ];

  const trips = bundleErrands(errands);
  assertEquals(trips[0].line, "2 حاجات من Store A في مشوار واحد: Milk، Bread");
});
