// 21 Groq keys, all rate-limited except the last: one callModel must walk the whole pool
// and use every key (MAX_KEYS used to be 20 and silently dropped key #21).
import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";

Deno.env.set("ZAD_PROVIDER", "gemini");
Deno.env.set("ZAD_API_KEY_1", "k1");
for (let n = 1; n <= 21; n++) Deno.env.set(`GROQ_API_KEY_${n}`, `groq${n}`);
Deno.env.set("ZAD_MODEL_FALLBACKS", "model-b");

const { callModel, setModelCooldownMsForTests } = await import("./callModel.ts");
setModelCooldownMsForTests(0);

Deno.test("21 Groq keys: 429 on keys 1-20 rotates to key 21 within one call", async () => {
  const used: string[] = [];
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request, init?: RequestInit) => {
    const url = String(input);
    if (!url.includes("api.groq.com")) {
      return Promise.resolve(new Response(JSON.stringify({ error: { code: 503, status: "UNAVAILABLE" } }), { status: 503 }));
    }
    const auth = String((init?.headers as Record<string, string>)?.authorization ?? "");
    const key = auth.replace("Bearer ", "");
    used.push(key);
    if (key === "groq21") {
      return Promise.resolve(new Response(JSON.stringify({ choices: [{ message: { content: "من groq21", tool_calls: [] } }], usage: {} }), { status: 200 }));
    }
    return Promise.resolve(new Response("{}", { status: 429, headers: { "retry-after": "30" } }));
  }) as typeof fetch;
  try {
    assertEquals((await callModel({
      model: "model-a", system: "s", tools: [],
      history: [{ role: "user" as const, text: "hi" }],
    })).text, "من groq21");
    assertEquals(new Set(used).size, 21);
  } finally {
    globalThis.fetch = original;
  }
});
