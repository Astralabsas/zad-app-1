// بند ٥٠: كلام عن السكر أو الأنسولين بيانات صحية: المدفوع بس، لا Groq ولا مفتاح مجاني.
// ملف لوحده: المسابح بتتقري وقت الاستيراد (زي callModel_free_after_paid_test.ts).
import { assert, assertEquals, assertRejects } from "https://deno.land/std@0.224.0/assert/mod.ts";

function load(env: Record<string, string>, tag: string) {
  for (const [k, v] of Object.entries(env)) Deno.env.set(k, v);
  return import(`./callModel.ts?${tag}`).finally(() => {
    // ZAD_PROVIDER بيتقري وقت النداء (cfg)، فبيفضل زي callModel_free_after_paid_test.ts.
    for (const k of Object.keys(env)) if (k !== "ZAD_PROVIDER") Deno.env.delete(k);
  }) as Promise<typeof import("./callModel.ts")>;
}

const BASE = { model: "model-a", system: "s", tools: [], history: [{ role: "user" as const, text: "قست السكر وطلع ٣٠٠" }] };

async function urls(run: () => Promise<unknown>): Promise<string[]> {
  const seen: string[] = [];
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request) => {
    seen.push(String(input));
    return Promise.resolve(new Response(JSON.stringify({ error: { code: 429, details: [] } }), { status: 429 }));
  }) as typeof fetch;
  try {
    await assertRejects(run);
  } finally {
    globalThis.fetch = original;
  }
  return seen;
}

Deno.test("no paid key: health text reaches no model at all", async () => {
  const m = await load({ ZAD_PROVIDER: "gemini", ZAD_API_KEY_1: "free1", GROQ_API_KEY_1: "groq1" }, "health-free");
  m.setModelCooldownMsForTests(0);
  assertEquals(await urls(() => m.callModel(BASE)), []);
});

Deno.test("paid key spent: health text never falls back to Groq or a free key", async () => {
  const m = await load(
    { ZAD_PROVIDER: "gemini", ZAD_PAID_KEY_1: "paid1", ZAD_API_KEY_1: "free1", GROQ_API_KEY_1: "groq1", ZAD_MODEL_FALLBACKS: "model-b" },
    "health-paid",
  );
  m.setModelCooldownMsForTests(0);
  const seen = await urls(() => m.callModel(BASE));
  assert(seen.length > 0);
  assert(seen.every((u) => !u.includes("groq") && u.includes("key=paid1")), seen.join("\n"));
});

Deno.test("every road a model reply takes to the customer passes the guard", async () => {
  const read = (p: string) => Deno.readTextFile(new URL(p, import.meta.url));
  const brain = await read("./index.ts");
  assert(brain.includes("const glucoseVerdict = guardGlucose("), "chat reply");
  assert(brain.includes("guardGlucose(modelText.trim(), message)"), "partial reply");
  assert(brain.includes("createGlucoseStreamGate("), "stream");
  assert((await read("./push.ts")).match(/guardGlucose\(/g)!.length >= 5, "both push channels");
  assert((await read("./execInsightsMemory.ts")).includes("guardGlucose("), "insights");
  assert((await read("./voiceMoments.ts")).includes("guardGlucose(composed.speech"), "voice moments");
  const core = await read("../zad-core-intelligence/index.ts");
  assert(core.includes("guardGlucose(text, userPrompt)") && core.includes("guardGlucoseDeep(value, userPrompt)"), "core");
});
