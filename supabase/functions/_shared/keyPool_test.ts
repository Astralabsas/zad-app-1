import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { publicContentKeys, aiDataTier, freeAfterPaidKeys, freeGeminiKeys, geminiKeys, groqKeys, MAX_KEYS } from "./keyPool.ts";

const envOf = (vars: Record<string, string>) => (n: string) => vars[n];

Deno.test("geminiKeys: reads past five — a sixth key is no longer ignored", () => {
  const vars: Record<string, string> = {};
  for (let n = 1; n <= 10; n++) vars[`ZAD_API_KEY_${n}`] = `g${n}`;
  assertEquals(geminiKeys(envOf(vars)).length, 10);
});

Deno.test("geminiKeys: a gap does not cut off the keys after it", () => {
  assertEquals(geminiKeys(envOf({ ZAD_API_KEY_1: "a", ZAD_API_KEY_7: "b" })), ["a", "b"]);
});

Deno.test("geminiKeys: duplicates and blanks drop out", () => {
  assertEquals(
    geminiKeys(envOf({ ZAD_API_KEY_1: "a", ZAD_API_KEY_2: " a ", ZAD_API_KEY_3: "  " })),
    ["a"],
  );
});

Deno.test("geminiKeys: legacy singular only when no numbered key is set", () => {
  assertEquals(geminiKeys(envOf({ GEMINI_API_KEY: "old" })), ["old"]);
  assertEquals(geminiKeys(envOf({ ZAD_API_KEY: "z", GEMINI_API_KEY: "old" })), ["z"]);
  assertEquals(geminiKeys(envOf({ ZAD_API_KEY_2: "n", GEMINI_API_KEY: "old" })), ["n"]);
  assertEquals(geminiKeys(envOf({})), []);
});

Deno.test("geminiKeys: stops at MAX_KEYS", () => {
  const vars: Record<string, string> = { [`ZAD_API_KEY_${MAX_KEYS + 1}`]: "over" };
  assertEquals(geminiKeys(envOf(vars)), []);
});

Deno.test("groqKeys: numbered keys then the singular, deduped", () => {
  assertEquals(
    groqKeys(envOf({ GROQ_API_KEY_1: "a", GROQ_API_KEY_6: "f", GROQ_API_KEY: "a" })),
    ["a", "f"],
  );
  assertEquals(groqKeys(envOf({ GROQ_API_KEY: "s" })), ["s"]);
});

Deno.test("geminiKeys: a paid key replaces the free pool entirely — no free fallback (ZAD_PLAN 8.2)", () => {
  const env = envOf({ ZAD_API_KEY_1: "free1", ZAD_API_KEY_2: "free2", GEMINI_API_KEY: "legacy", ZAD_PAID_KEY_1: "paid1", ZAD_PAID_KEY_3: "paid3" });
  assertEquals(geminiKeys(env), ["paid1", "paid3"]);
  assertEquals(aiDataTier(env), "paid");
});

Deno.test("geminiKeys: without a paid key nothing changes, and the tier says free", () => {
  const env = envOf({ ZAD_API_KEY_1: "free1", ZAD_PAID_KEY_1: "  " });
  assertEquals(geminiKeys(env), ["free1"]);
  assertEquals(aiDataTier(env), "free");
});

Deno.test("a paid key carries customer data alone; the free keys stay readable for the test account", () => {
  const env = envOf({ ZAD_PAID_KEY_1: "paid", ZAD_API_KEY_1: "f1", ZAD_API_KEY_2: "f2" });
  assertEquals(geminiKeys(env), ["paid"]);
  assertEquals(freeGeminiKeys(env), ["f1", "f2"]);
  assertEquals(aiDataTier(env), "paid");
  assertEquals(freeGeminiKeys(envOf({ GEMINI_API_KEY: "old" })), ["old"]);
});

Deno.test("public-content keys: the free pool first, the paid key last, no customer-data pool change", () => {
  const env = (n: string) => ({ ZAD_API_KEY_1: "f1", ZAD_API_KEY_2: "f2", ZAD_PAID_KEY_1: "p1" } as Record<string, string>)[n];
  assertEquals(publicContentKeys(env), ["f1", "f2", "p1"]);
  assertEquals(geminiKeys(env), ["p1"]);
});

Deno.test("customer data never goes to a free key after the paid one, whatever the secret says", () => {
  const both = { ZAD_PAID_KEY_1: "paid", ZAD_API_KEY_1: "f1", ZAD_API_KEY_2: "f2", ZAD_FREE_AFTER_PAID: "1" };
  assertEquals(freeAfterPaidKeys(envOf(both)), []);
  assertEquals(geminiKeys(envOf(both)), ["paid"]);
});

Deno.test("groqKeys: 21 numbered keys + singular are all in the pool (owner rotates 21 paid keys)", () => {
  const vars: Record<string, string> = { GROQ_API_KEY: "single" };
  for (let n = 1; n <= 21; n++) vars[`GROQ_API_KEY_${n}`] = `g${n}`;
  const pool = groqKeys(envOf(vars));
  assertEquals(pool.length, 22);
  assertEquals(pool[20], "g21");
  assertEquals(MAX_KEYS >= 21, true);
});
