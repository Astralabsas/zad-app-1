import { assertEquals } from "jsr:@std/assert@1";
import { outcomeWhy } from "./outcomeWhy.ts";

Deno.test("outcomeWhy returns null if offered < 3", () => {
  const result = outcomeWhy("Ali", {
    offered: 2,
    accepted: 2,
    done: 2,
    medianMinutesToDone: 10,
  });
  assertEquals(result, null);
});

Deno.test("outcomeWhy returns line with median minutes", () => {
  const result = outcomeWhy("Ali", {
    offered: 4,
    accepted: 4,
    done: 3,
    medianMinutesToDone: 19.6,
  });
  assertEquals(result, "Ali خلّص 3 من 4 طلبات آخر شهر، في حوالي 20 دقيقة");
});

Deno.test("outcomeWhy returns line without median minutes", () => {
  const result = outcomeWhy("Ali", {
    offered: 4,
    accepted: 4,
    done: 3,
    medianMinutesToDone: null,
  });
  assertEquals(result, "Ali خلّص 3 من 4 طلبات آخر شهر");
});

Deno.test("outcomeWhy returns null if rate < 50", () => {
  const result = outcomeWhy("Ali", {
    offered: 4,
    accepted: 4,
    done: 1,
    medianMinutesToDone: null,
  });
  assertEquals(result, null);
});

Deno.test("outcomeWhy returns line if rate is exactly 50", () => {
  const result = outcomeWhy("Ali", {
    offered: 4,
    accepted: 4,
    done: 2,
    medianMinutesToDone: null,
  });
  assertEquals(result, "Ali خلّص 2 من 4 طلبات آخر شهر");
});
