import {
  assertEquals,
} from "jsr:@std/assert@1";
import {
  stockAsk,
  type Bought,
  type Used,
} from "./stockAsk.ts";

const NOW = "2024-01-10T00:00:00Z";

Deno.test("nothing bought returns null", () => {
  const res = stockAsk([], [], NOW, []);
  assertEquals(res, null);
});

Deno.test("used after purchase closes it", () => {
  const bought: Bought[] = [{ item: "Meat", boughtAt: "2024-01-01T00:00:00Z", byMember: null, perishDays: 5 }];
  const used: Used[] = [{ item: "Meat", at: "2024-01-03T00:00:00Z" }];
  const res = stockAsk(bought, used, NOW, []);
  assertEquals(res, null);
});

Deno.test("used before purchase does not close", () => {
  const bought: Bought[] = [{ item: "Fish", boughtAt: "2024-01-05T00:00:00Z", byMember: null, perishDays: 2 }];
  const used: Used[] = [{ item: "Fish", at: "2024-01-01T00:00:00Z" }];
  const res = stockAsk(bought, used, NOW, []);
  // daysSince = 5, perishDays=2 => candidate
  assertEquals(res?.item, "Fish");
});

Deno.test("not yet perished returns null", () => {
  const bought: Bought[] = [{ item: "Eggs", boughtAt: "2024-01-09T00:00:00Z", byMember: null, perishDays: 3 }];
  const res = stockAsk(bought, [], NOW, []);
  assertEquals(res, null);
});

Deno.test("asked list skips case/space insensitive", () => {
  const bought: Bought[] = [{ item: "  Bread ", boughtAt: "2023-12-30T00:00:00Z", byMember: null, perishDays: 5 }];
  const res = stockAsk(bought, [], NOW, ["bread"]);
  assertEquals(res, null);
});

Deno.test("pick largest overdue with tie rules", () => {
  const bought: Bought[] = [
    { item: "Apple", boughtAt: "2023-12-20T00:00:00Z", byMember: null, perishDays: 5 }, // daysSince 21, overdue 16
    { item: "Banana", boughtAt: "2023-12-25T00:00:00Z", byMember: null, perishDays: 5 }, // daysSince 16, overdue 11
    { item: "Carrot", boughtAt: "2023-12-20T00:00:00Z", byMember: null, perishDays: 5 }, // same overdue as Apple, later tie by earlier boughtAt (same) then item asc => Apple before Carrot
  ];
  const res = stockAsk(bought, [], NOW, []);
  assertEquals(res?.item, "Apple");
});

Deno.test("byMember wording and Arabic-Indic digits", () => {
  const bought: Bought[] = [
    { item: "Lamb", boughtAt: "2023-12-01T00:00:00Z", byMember: "Ali", perishDays: 10 },
  ];
  const res = stockAsk(bought, [], NOW, []);
  // daysSince = 40, Arabic-Indic ٤٠
  assertEquals(res?.question, "Lamb اللي Ali جابه من ٤٠ يوم اتستعمل؟");
});

Deno.test("multiple candidates with same overdue, earlier boughtAt wins", () => {
  const bought: Bought[] = [
    { item: "Zucchini", boughtAt: "2023-12-15T00:00:00Z", byMember: null, perishDays: 5 }, // daysSince 26, overdue 21
    { item: "Yam", boughtAt: "2023-12-10T00:00:00Z", byMember: null, perishDays: 0 }, // daysSince 31, overdue 31 (larger)
  ];
  const res = stockAsk(bought, [], NOW, []);
  assertEquals(res?.item, "Yam");
});
