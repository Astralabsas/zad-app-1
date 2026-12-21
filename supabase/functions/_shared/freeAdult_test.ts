import { assertEquals } from "jsr:@std/assert";
import { Adult, freeAdult, Slot } from "./freeAdult.ts";

Deno.test("me + mom (free) + kid (minor, free) -> mom", () => {
  const adults: Adult[] = [
    { userId: "me", alias: "Me", minor: false },
    { userId: "mom", alias: "Mom", minor: false },
    { userId: "kid", alias: "Kid", minor: true },
  ];
  const clash: Slot = { startMin: 540, endMin: 600 };
  const result = freeAdult(clash, "me", adults, {});
  assertEquals(result?.userId, "mom");
});

Deno.test("mom busy 9:00-10:00 (540-600), clash 540-600 -> null when she is the only other adult", () => {
  const adults: Adult[] = [{ userId: "mom", alias: "Mom", minor: false }];
  const clash: Slot = { startMin: 540, endMin: 600 };
  const busy = { mom: [{ startMin: 540, endMin: 600 }] };
  assertEquals(freeAdult(clash, "me", adults, busy), null);
});

Deno.test("touching: mom busy 600-660, clash 540-600 -> mom", () => {
  const adults: Adult[] = [{ userId: "mom", alias: "Mom", minor: false }];
  const clash: Slot = { startMin: 540, endMin: 600 };
  const busy = { mom: [{ startMin: 600, endMin: 660 }] };
  const result = freeAdult(clash, "me", adults, busy);
  assertEquals(result?.userId, "mom");
});

Deno.test("two free adults: least busy minutes wins; equal minutes -> first in input", () => {
  const clash: Slot = { startMin: 540, endMin: 600 };

  // Case: different busy totals
  const adults1: Adult[] = [
    { userId: "dad", alias: "Dad", minor: false },
    { userId: "mom", alias: "Mom", minor: false },
  ];
  const busy1 = {
    dad: [{ startMin: 0, endMin: 120 }], // 120 mins
    mom: [{ startMin: 0, endMin: 30 }], // 30 mins
  };
  assertEquals(freeAdult(clash, "me", adults1, busy1)?.userId, "mom");

  // Case: equal busy totals
  const busy2 = {
    dad: [{ startMin: 0, endMin: 60 }],
    mom: [{ startMin: 120, endMin: 180 }],
  };
  assertEquals(freeAdult(clash, "me", adults1, busy2)?.userId, "dad");
});

Deno.test("missing busy entry -> free", () => {
  const adults: Adult[] = [{ userId: "mom", alias: "Mom", minor: false }];
  const clash: Slot = { startMin: 540, endMin: 600 };
  assertEquals(freeAdult(clash, "me", adults, {})?.userId, "mom");
});

Deno.test("clash 600-600 and clash NaN -> null", () => {
  const adults: Adult[] = [{ userId: "mom", alias: "Mom", minor: false }];
  assertEquals(
    freeAdult({ startMin: 600, endMin: 600 }, "me", adults, {}),
    null,
  );
  assertEquals(
    freeAdult({ startMin: NaN, endMin: 600 }, "me", adults, {}),
    null,
  );
});

Deno.test("me is never returned even if free and the only adult -> null", () => {
  const adults: Adult[] = [{ userId: "me", alias: "Me", minor: false }];
  const clash: Slot = { startMin: 540, endMin: 600 };
  assertEquals(freeAdult(clash, "me", adults, {}), null);
});
