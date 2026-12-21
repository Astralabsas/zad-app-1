import { assertEquals } from "jsr:@std/assert@1";
import { errandsBoughtElsewhere } from "./errandBoughtElsewhere.ts";

Deno.test("errandsBoughtElsewhere logic", () => {
  const open = [
    { id: "1", item: "لبن", runner: "A", createdAt: "2023-01-02T00:00:00Z" },
    { id: "2", item: "خبز", runner: "B", createdAt: "2023-01-02T00:00:00Z" },
    { id: "3", item: "سكر", runner: "C", createdAt: "2023-01-02T00:00:00Z" },
    { id: "4", item: "لبن", runner: "D", createdAt: "2023-01-02T00:00:00Z" },
  ];

  const purchases = [
    { item: "اللبن كامل الدسم", buyer: "X", at: "2023-01-03T00:00:00Z" }, // Match 1
    { item: "خبز", buyer: "B", at: "2023-01-03T00:00:00Z" }, // Runner match (ignore)
    { item: "سكر", buyer: "Y", at: "2023-01-01T00:00:00Z" }, // Before creation (ignore)
    { item: "لبنة", buyer: "Z", at: "2023-01-03T00:00:00Z" }, // No match
    { item: "اللبن كامل الدسم", buyer: "X", at: "2023-01-03T00:00:00Z" }, // Duplicate match 4
  ];

  const result = errandsBoughtElsewhere(open, purchases);
  assertEquals(result, ["1", "4"]);
});

Deno.test("errand with more words matches a shorter purchase", () => {
  const open = [{
    id: "e",
    item: "لبن كامل الدسم",
    runner: "A",
    createdAt: "2023-01-02T00:00:00Z",
  }];
  assertEquals(
    errandsBoughtElsewhere(open, [{
      item: "لبن",
      buyer: "B",
      at: "2023-01-02T00:00:00Z",
    }]),
    ["e"],
  );
  assertEquals(
    errandsBoughtElsewhere(open, [{
      item: "",
      buyer: "B",
      at: "2023-01-03T00:00:00Z",
    }]),
    [],
  );
});

Deno.test("لبن does not match لبنة", () => {
  const open = [{
    id: "e",
    item: "لبن",
    runner: "A",
    createdAt: "2023-01-02T00:00:00Z",
  }];
  assertEquals(
    errandsBoughtElsewhere(open, [{
      item: "لبنة",
      buyer: "B",
      at: "2023-01-03T00:00:00Z",
    }]),
    [],
  );
});
