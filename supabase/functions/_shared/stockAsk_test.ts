import { assertEquals } from "jsr:@std/assert@1";
import { stockAsk, Bought, Used } from "./stockAsk.ts";

Deno.test("nothing bought -> null", () => {
  const result = stockAsk([], [], "2026-03-10T12:00:00Z", []);
  assertEquals(result, null);
});

Deno.test("used after purchase -> null", () => {
  const bought: Bought[] = [
    { item: "Meat", boughtAt: "2026-03-01T10:00:00Z", byMember: null, perishDays: 2 },
  ];
  const used: Used[] = [
    { item: "meat", at: "2026-03-01T11:00:00Z" },
  ];
  const result = stockAsk(bought, used, "2026-03-05T10:00:00Z", []);
  assertEquals(result, null);
});

Deno.test("used before purchase does not close it", () => {
  const bought: Bought[] = [
    { item: "Chicken", boughtAt: "2026-03-03T10:00:00Z", byMember: null, perishDays: 2 },
  ];
  const used: Used[] = [
    { item: "chicken", at: "2026-03-01T10:00:00Z" },
  ];
  const result = stockAsk(bought, used, "2026-03-06T10:00:00Z", []);
  assertEquals(result, {
    item: "Chicken",
    question: "Chicken اللي اشتريته من ٣ يوم استُخدم؟",
    daysSince: 3,
  });
});

Deno.test("not yet perishDays -> null", () => {
  const bought: Bought[] = [
    { item: "Fish", boughtAt: "2026-03-05T10:00:00Z", byMember: null, perishDays: 3 },
  ];
  const result = stockAsk(bought, [], "2026-03-06T10:00:00Z", []);
  assertEquals(result, null);
});

Deno.test("asked list skips (case/space-insensitive)", () => {
  const bought: Bought[] = [
    { item: " Ground Beef ", boughtAt: "2026-03-01T10:00:00Z", byMember: null, perishDays: 2 },
  ];
  const asked = ["ground beef"];
  const result = stockAsk(bought, [], "2026-03-05T10:00:00Z", asked);
  assertEquals(result, null);
});

Deno.test("pick by largest overdue with tie rules", () => {
  const bought: Bought[] = [
    { item: "Meat", boughtAt: "2026-03-03T10:00:00Z", byMember: null, perishDays: 2 }, // overdue 3
    { item: "Salmon", boughtAt: "2026-03-01T10:00:00Z", byMember: null, perishDays: 4 }, // overdue 3, earlier boughtAt
    { item: "Fish", boughtAt: "2026-03-01T10:00:00Z", byMember: null, perishDays: 4 }, // overdue 3, earlier boughtAt, item "Fish" < "Salmon"
    { item: "Chicken", boughtAt: "2026-03-02T10:00:00Z", byMember: null, perishDays: 5 }, // overdue 1
  ];
  const result = stockAsk(bought, [], "2026-03-08T10:00:00Z", []);
  assertEquals(result, {
    item: "Fish",
    question: "Fish اللي اشتريته من ٧ يوم استُخدم؟",
    daysSince: 7,
  });
});

Deno.test("byMember wording", () => {
  const bought: Bought[] = [
    { item: "Steak", boughtAt: "2026-03-01T10:00:00Z", byMember: "أحمد", perishDays: 2 },
  ];
  const result = stockAsk(bought, [], "2026-03-06T10:00:00Z", []);
  assertEquals(result, {
    item: "Steak",
    question: "Steak اللي اشتراه أحمد من ٥ يوم استُخدم؟",
    daysSince: 5,
  });
});

Deno.test("Arabic-Indic digits", () => {
  const bought: Bought[] = [
    { item: "Lamb", boughtAt: "2026-03-01T00:00:00Z", byMember: null, perishDays: 1 },
  ];
  const result = stockAsk(bought, [], "2026-03-13T00:00:00Z", []);
  assertEquals(result, {
    item: "Lamb",
    question: "Lamb اللي اشتريته من ١٢ يوم استُخدم؟",
    daysSince: 12,
  });
});
