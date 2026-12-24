// Groq: a broken text gets one more try at temperature 0; a 413 gets one smaller request.
import { assert, assertEquals, assertRejects } from "https://deno.land/std@0.224.0/assert/mod.ts";

Deno.env.set("ZAD_PROVIDER", "gemini");
Deno.env.set("ZAD_API_KEY_1", "k1");
Deno.env.set("GROQ_API_KEY_1", "g1");
Deno.env.set("ZAD_MODEL_FALLBACKS", "model-b");

const { callModel, setModelCooldownMsForTests } = await import("./callModel.ts");
setModelCooldownMsForTests(0);

const BROKEN = "...\n...\n...\n...\nتمام";
const ok = (content: string) => new Response(JSON.stringify({ choices: [{ message: { content } }], usage: {} }), { status: 200 });

async function run(replies: (() => Response)[], sent: any[]) {
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request, init?: RequestInit) => {
    if (!String(input).includes("api.groq.com")) {
      return Promise.resolve(new Response(JSON.stringify({ error: { code: 503, status: "UNAVAILABLE" } }), { status: 503 }));
    }
    sent.push(JSON.parse(String(init?.body)));
    return Promise.resolve(replies[Math.min(sent.length, replies.length) - 1]());
  }) as typeof fetch;
  try {
    return await callModel({ model: "model-a", system: "س".repeat(30_000), tools: [], history: [{ role: "user" as const, text: "hi" }] });
  } finally {
    globalThis.fetch = original;
  }
}

Deno.test("broken text: one more try at temperature 0", async () => {
  const sent: any[] = [];
  assertEquals((await run([() => ok(BROKEN), () => ok("تمام")], sent)).text, "تمام");
  assertEquals(sent.length, 2);
  assertEquals(sent[1].temperature, 0);
});

Deno.test("broken twice: the failure path, and no third try", async () => {
  const sent: any[] = [];
  await assertRejects(() => run([() => ok(BROKEN)], sent));
  assertEquals(sent.length, 2);
});

Deno.test("413: one smaller request, not the same size again", async () => {
  const sent: any[] = [];
  const tooLarge = () => new Response("Request too large", { status: 413 });
  assertEquals((await run([tooLarge, () => ok("تمام")], sent)).text, "تمام");
  assert(sent[1].messages[0].content.length < sent[0].messages[0].content.length * 0.8);
  const again: any[] = [];
  await assertRejects(() => run([tooLarge], again));
  assertEquals(again.length, 2);
});

Deno.test("the big model's daily share is spent on every key: the small one answers", async () => {
  const sent: any[] = [];
  const spent = () => new Response(JSON.stringify({ error: { message: "requests per day" } }), { status: 429, headers: { "retry-after": "600" } });
  assertEquals((await run([spent, () => ok("تمام")], sent)).text, "تمام");
  assertEquals(sent.map((s) => s.model), ["openai/gpt-oss-120b", "openai/gpt-oss-20b"]);
});
