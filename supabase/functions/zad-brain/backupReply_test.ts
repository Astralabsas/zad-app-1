import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";

Deno.env.set("ZAD_PROVIDER", "gemini");
// _1 like every other test: env is process-wide, and a bare GROQ_API_KEY would leak a 5th key into later files.
Deno.env.set("GROQ_API_KEY_1", "g1");
Deno.env.set("ZAD_API_KEY_1", "k1");
Deno.env.set("ZAD_MODEL_FALLBACKS", "model-b");
const { callModel, setModelCooldownMsForTests } = await import("./callModel.ts");
const { isBackupModel, isBackupReply } = await import("./backupReply.ts");
setModelCooldownMsForTests(0);

Deno.test("a reply the backup model wrote is marked, after callModel fell out to Groq", async () => {
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request) => {
    const url = String(input instanceof Request ? input.url : input);
    if (!url.includes("groq.com")) return Promise.resolve(new Response(JSON.stringify({ error: { code: 503, status: "UNAVAILABLE" } }), { status: 503 }));
    return Promise.resolve(
      new Response(JSON.stringify({ choices: [{ message: { content: "عندك رز ومكرونة." }, finish_reason: "stop" }], usage: {} })),
    );
  }) as typeof fetch;
  try {
    const reply = await callModel({ model: "gemini-2.5-flash", system: "s", tools: [], history: [{ role: "user", text: "هاي" }] });
    assertEquals(isBackupModel(reply.model), true);
    assertEquals(isBackupReply(reply.text, reply.text), true);
  } finally {
    globalThis.fetch = original;
  }
});

Deno.test("a Gemini reply and a system-written reply are not marked", () => {
  assertEquals(isBackupModel("gemini-2.5-flash"), false);
  assertEquals(isBackupModel(undefined), false);
  // Gemini wrote it: no backup words were kept.
  assertEquals(isBackupReply("عندك رز.", ""), false);
  // The backup model claimed a write and a guard replaced all of it.
  assertEquals(isBackupReply("لسه ما سجلتش حاجة.", "تمام، سجلتلك القهوة."), false);
  // A guard dropped one sentence; the rest is still the backup model's.
  assertEquals(isBackupReply("عندك رز.", "عندك رز. تحب حاجة تانية؟"), true);
});
