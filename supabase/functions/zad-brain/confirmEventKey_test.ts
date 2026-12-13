import { assert, assertEquals, assertNotEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { confirmEventKey, intentKey } from "./commitIntent.ts";

const input = { amount: 120, category: "مطاعم", description: "غدا", occurred_at: "2026-12-13T13:05:00Z" };
const t = Date.parse("2026-12-13T13:06:00Z");

Deno.test("the same proposal confirmed twice in a row has one key (plan 1.4, R7)", async () => {
  assertEquals(await confirmEventKey(undefined, input, t), await confirmEventKey(undefined, input, t + 30_000));
});

Deno.test("key order in the input does not matter", async () => {
  const reordered = { occurred_at: input.occurred_at, description: "غدا", category: "مطاعم", amount: 120 };
  assertEquals(await confirmEventKey(null, input, t), await confirmEventKey(null, reordered, t));
});

Deno.test("a different proposal, or the same one much later, is a new write", async () => {
  assertNotEquals(await confirmEventKey(null, input, t), await confirmEventKey(null, { ...input, amount: 121 }, t));
  assertNotEquals(await confirmEventKey(null, input, t), await confirmEventKey(null, input, t + 3_600_000));
});

Deno.test("a key from the client wins, and the door key stays within 100 characters", async () => {
  assertEquals(await confirmEventKey("card-42", input, t), "card-42");
  const k = await intentKey({ source: "confirm", runId: null, eventKey: await confirmEventKey(null, input, t) } as any, "log_transaction", input);
  assert(k.length <= 100, k);
  assert(k.startsWith("log_transaction:confirm:"), k);
});
