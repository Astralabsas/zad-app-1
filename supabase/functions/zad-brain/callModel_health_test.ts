// بند ٥٠: كلام عن السكر أو الأنسولين بيانات صحية: المدفوع بس، لا Groq ولا مفتاح مجاني.
// ملف لوحده: المسابح بتتقري وقت الاستيراد (زي callModel_free_after_paid_test.ts).
import { assert, assertEquals, assertRejects } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { HEALTH_CLOSED_REPLY } from "../_shared/or/glucoseGuard.ts";
import { chatBodyEmpty } from "./gate.ts";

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

Deno.test("an older insulin line does not close the chat: Groq gets the talk without it", async () => {
  const m = await load({ ZAD_PROVIDER: "gemini", ZAD_PAID_KEY_1: "paid1", GROQ_API_KEY_1: "groq1" }, "health-history");
  m.setModelCooldownMsForTests(0);
  let sent: { role: string; content: string | null; tool_calls?: unknown[] }[] = [];
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request, init?: RequestInit) => {
    if (!String(input).includes("groq")) return Promise.resolve(new Response(JSON.stringify({ error: { code: 429, details: [] } }), { status: 429 }));
    sent = JSON.parse(String(init?.body)).messages;
    return Promise.resolve(new Response(JSON.stringify({ choices: [{ message: { content: "هالة تقدر تستناه." } }], usage: {} }), { status: 200 }));
  }) as typeof fetch;
  try {
    const reply = await m.callModel({
      ...BASE,
      history: [
        { role: "user", text: "التلاجة عطلت والأنسولين بتاع أمي جواها" },
        { role: "assistant", text: "اسأل الصيدلي عن الأنسولين دلوقتي." },
        { role: "user", text: "مين يستنى الفني؟" },
        { role: "assistant", text: "هشوف قبل ما نتكلم عن الأنسولين.", toolCalls: [{ id: "c1", name: "family_day", input: {} }] },
        { role: "tool", results: [{ id: "c1", name: "family_day", content: "هالة في البيت" }] },
      ],
    });
    assertEquals(reply.text, "هالة تقدر تستناه.");
    assert(!JSON.stringify(sent).includes("أنسولين"), JSON.stringify(sent));
    assertEquals(sent.map((x) => x.role), ["system", "user", "assistant", "tool"]);
    assertEquals(sent[2].tool_calls?.length, 1);
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test("health text with no open model gets words and its attempt back, not «busy»", async () => {
  const brain = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  assert(/if \(mentionsGlucose\(message\)\) \{[\s\S]{0,500}ok: true, error: "health_model_closed", reply/.test(brain));
  assertEquals(chatBodyEmpty(200, { ok: true, error: "health_model_closed", reply: HEALTH_CLOSED_REPLY.ar }), true);
  // ولا جرعة ولا رقم في الرد نفسه.
  for (const text of Object.values(HEALTH_CLOSED_REPLY)) assert(!/[0-9٠-٩]/.test(text), text);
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
