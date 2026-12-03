// المدفوع خلص على السلسلة كلها ⇒ جروك، ومفيش مفتاح مجاني بيتلمس حتى لو ZAD_FREE_AFTER_PAID=1 (٢٠٢٦-١٢-٠٣).
// ملف لوحده: المسابح ثوابت بتتقري وقت الاستيراد، فالـenv لازم يتظبط قبله (زي callModel_failover_test.ts).
import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";

Deno.env.set("ZAD_PROVIDER", "gemini");
Deno.env.set("ZAD_PAID_KEY_1", "paid1");
Deno.env.set("ZAD_API_KEY_1", "free1");
Deno.env.set("ZAD_API_KEY_2", "free2");
Deno.env.set("GROQ_API_KEY_1", "groq1");
Deno.env.set("ZAD_MODEL_FALLBACKS", "model-b");
Deno.env.set("ZAD_FREE_AFTER_PAID", "1");

const { callModel, resetPaidSpentForTests, setModelCooldownMsForTests } = await import("./callModel.ts?free-after-paid");
// The pools are read; leave no key behind for the test files that run after this one in the same process.
for (const k of ["ZAD_PAID_KEY_1", "ZAD_API_KEY_1", "ZAD_API_KEY_2", "GROQ_API_KEY_1", "ZAD_MODEL_FALLBACKS", "ZAD_FREE_AFTER_PAID"]) {
  Deno.env.delete(k);
}
setModelCooldownMsForTests(0);

const BASE = {
  model: "model-a",
  system: "s",
  tools: [],
  history: [{ role: "user" as const, text: "hi" }],
};

const quota429 = () =>
  new Response(JSON.stringify({ error: { code: 429, details: [] } }), { status: 429 });
Deno.test("the paid key spent ⇒ Groq answers and no free key is ever called", async () => {
  const geminiKeysUsed: string[] = [];
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request) => {
    if (String(input).includes("groq")) {
      return Promise.resolve(new Response(JSON.stringify({ choices: [{ message: { content: "تمام" } }] }), { status: 200 }));
    }
    geminiKeysUsed.push(new URL(String(input)).searchParams.get("key") ?? "");
    return Promise.resolve(quota429());
  }) as typeof fetch;
  try {
    resetPaidSpentForTests();
    await callModel(BASE);
    assert(geminiKeysUsed.length > 0);
    assert(!geminiKeysUsed.some((k) => k.includes("free")), geminiKeysUsed.join(","));
    assertEquals(geminiKeysUsed.filter((k) => k !== "paid1"), []);
  } finally {
    globalThis.fetch = original;
  }
});
