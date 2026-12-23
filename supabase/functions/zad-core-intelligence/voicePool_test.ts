import { GEMINI_TTS_CHAIN } from "../_shared/zadVoice.ts";
// اختبارات مسبح مفاتيح TTS: 429 على مفتاح → ينط للمفتاح التالي،
// و404 على موديل → ينط للموديل الاحتياطي بنفس المفتاح. كل النداءات mock fetcher.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { freshTtsPool, parseVoiceLock, requestGeminiVoiceWithPool, requestVoiceWithFallback, ttsAttemptTimeoutMs, ttsKeyOrder } from "./voice.ts";

function audioResponse(): Response {
  return new Response(
    JSON.stringify({
      candidates: [{ content: { parts: [{ inlineData: { data: btoa("pcm-bytes") } }] } }],
    }),
    { status: 200 },
  );
}

Deno.test("TTS pool: 429 على المفتاح الأول ينط للتاني ويرجّع صوت", async () => {
  const calls: Array<{ key: string; model: string }> = [];
  const mockFetcher: typeof fetch = (input, init) => {
    const url = String(input);
    const key = String(((init as RequestInit)?.headers as Record<string, string> | undefined)?.["x-goog-api-key"] ?? "");
    const model = url.split("/models/")[1]?.split(":")[0] ?? "";
    calls.push({ key, model });
    if (key === "KEY1") return Promise.resolve(new Response("rate limited", { status: 429 }));
    return Promise.resolve(audioResponse());
  };
  const res = await requestGeminiVoiceWithPool(
    { text: "مرحبا", voiceId: "Kore" } as any,
    ["KEY1", "KEY2"],
    mockFetcher,
    "",
    undefined,
    freshTtsPool(),
  );
  assertEquals(res.status, 200);
  // الكوتة لكل موديل: KEY1 بيتجرب على موديلات السلسلة الأربعة (كل واحد عداده لوحده)، بعدين KEY2.
  assertEquals(calls.length, 5);
  assertEquals(calls.slice(0, 4).every((c) => c.key === "KEY1"), true);
  assertEquals(calls[4].key, "KEY2");
  // نص المفتاح مايبانش في أي رد
  const bodyText = await res.clone().text();
  assertEquals(bodyText.includes("KEY1") || bodyText.includes("KEY2"), false);
});

Deno.test("TTS pool: 404 على الموديل الأساسي ينط للاحتياطي بنفس المفتاح", async () => {
  const calls: Array<{ key: string; model: string; status: number }> = [];
  const mockFetcher: typeof fetch = (input, init) => {
    const url = String(input);
    const key = String(((init as RequestInit)?.headers as Record<string, string> | undefined)?.["x-goog-api-key"] ?? "");
    const model = url.split("/models/")[1]?.split(":")[0] ?? "";
    calls.push({ key, model, status: 0 });
    if (model === "primary-model") return Promise.resolve(new Response("not found", { status: 404 }));
    return Promise.resolve(audioResponse());
  };
  const res = await requestGeminiVoiceWithPool(
    { text: "مرحبا", voiceId: "Kore" } as any,
    ["KEY1"],
    mockFetcher,
    "",
    ["primary-model", "fallback-model"],
    freshTtsPool(),
  );
  assertEquals(res.status, 200);
  assertEquals(calls.length, 2);
  assertEquals(calls[0].model, "primary-model");
  assertEquals(calls[1].model, "fallback-model");
  assertEquals(calls[1].key, "KEY1");
});

Deno.test("TTS pool: استنفاد المسبح كله يرجّع 502 بمحاولات مبرهنة بدون مفاتيح", async () => {
  const mockFetcher: typeof fetch = () => Promise.resolve(new Response("down", { status: 500 }));
  const res = await requestGeminiVoiceWithPool(
    { text: "مرحبا", voiceId: "Kore" } as any,
    ["KEY1", "KEY2"],
    mockFetcher,
    "",
    ["m1", "m2"],
    freshTtsPool(),
  );
  assertEquals(res.status, 502);
  const body = await res.json();
  assertEquals(Array.isArray(body.attempts), true);
  assertEquals(body.attempts.length, 2); // 5xx = مشكلة مفتاح → محاولة واحدة لكل مفتاح
  const serialized = JSON.stringify(body);
  assertEquals(serialized.includes("KEY1") || serialized.includes("KEY2"), false);
});

Deno.test("TTS pool: 503 على موديل ينقل للاحتياطي ومايتجربش تاني بباقي المفاتيح", async () => {
  const calls: Array<{ key: string; model: string }> = [];
  const mockFetcher: typeof fetch = (input, init) => {
    const url = String(input);
    const key = String(((init as RequestInit)?.headers as Record<string, string> | undefined)?.["x-goog-api-key"] ?? "");
    const model = url.split("/models/")[1]?.split(":")[0] ?? "";
    calls.push({ key, model });
    if (model === "busy") return Promise.resolve(new Response("high demand", { status: 503 }));
    if (key === "KEY1") return Promise.resolve(new Response("rate limited", { status: 429 }));
    return Promise.resolve(audioResponse());
  };
  const res = await requestGeminiVoiceWithPool(
    { text: "مرحبا", voiceId: "Kore" } as any,
    ["KEY1", "KEY2", "KEY3"],
    mockFetcher,
    "",
    ["busy", "calm"],
    freshTtsPool(),
  );
  assertEquals(res.status, 200);
  assertEquals(calls, [
    { key: "KEY1", model: "busy" },
    { key: "KEY1", model: "calm" },
    { key: "KEY2", model: "calm" },
  ]);
});

Deno.test("TTS pool: مفيش مفاتيح أصلاً يرجّع 503 صريح", async () => {
  const res = await requestGeminiVoiceWithPool(
    { text: "مرحبا", voiceId: "Kore" } as any,
    [],
    () => Promise.resolve(audioResponse()),
  );
  assertEquals(res.status, 503);
});

Deno.test("TTS pool: each request starts at the next key", () => {
  const pool = freshTtsPool();
  assertEquals(ttsKeyOrder(3, pool, 0), [0, 1, 2]);
  assertEquals(ttsKeyOrder(3, pool, 0), [1, 2, 0]);
  assertEquals(ttsKeyOrder(3, pool, 0), [2, 0, 1]);
  assertEquals(ttsKeyOrder(3, pool, 0), [0, 1, 2]);
});

Deno.test("TTS pool: a key that answered 429 is tried last for a minute", async () => {
  const pool = freshTtsPool();
  const calls: string[] = [];
  const fetcher: typeof fetch = (_input, init) => {
    const key = String(((init as RequestInit)?.headers as Record<string, string>)["x-goog-api-key"]);
    calls.push(key);
    return Promise.resolve(key === "KEY1" ? new Response("rate limited", { status: 429 }) : audioResponse());
  };
  let t = 1_000;
  const clock = () => t;
  await requestGeminiVoiceWithPool({ text: "أ", voiceId: "Kore" } as any, ["KEY1", "KEY2"], fetcher, "", ["m"], pool, clock);
  // Next request would start at KEY2 anyway; the one after would start at KEY1 again —
  // but KEY1 is still cooling, so KEY2 goes first.
  await requestGeminiVoiceWithPool({ text: "ب", voiceId: "Kore" } as any, ["KEY1", "KEY2"], fetcher, "", ["m"], pool, clock);
  calls.length = 0;
  await requestGeminiVoiceWithPool({ text: "ج", voiceId: "Kore" } as any, ["KEY1", "KEY2"], fetcher, "", ["m"], pool, clock);
  assertEquals(calls, ["KEY2"]);
  // After the minute it is back in its turn.
  t += 61_000;
  assertEquals(ttsKeyOrder(2, pool, t)[0], 1);
  assertEquals(ttsKeyOrder(2, pool, t)[0], 0);
});

Deno.test("TTS pool: past the time budget Gemini is left for the fallback", async () => {
  let t = 0;
  const calls: string[] = [];
  const fetcher: typeof fetch = (_input, init) => {
    calls.push(String(((init as RequestInit)?.headers as Record<string, string>)["x-goog-api-key"]));
    t += 9_000; // every attempt is slow
    return Promise.resolve(new Response("down", { status: 500 }));
  };
  const res = await requestGeminiVoiceWithPool(
    { text: "مرحبا", voiceId: "Kore" } as any, ["K1", "K2", "K3", "K4", "K5"], fetcher, "", ["m"], freshTtsPool(), () => t,
  );
  assertEquals(res.status, 502);
  assertEquals(calls.length, 1); // 0s — the next would start at 9s, past the 8s budget
});

Deno.test("TTS pool: a model's daily quota gone on a key — the next model on the same key speaks", async () => {
  const calls: Array<{ key: string; model: string }> = [];
  const mockFetcher: typeof fetch = (input, init) => {
    const url = String(input);
    const key = String(((init as RequestInit)?.headers as Record<string, string> | undefined)?.["x-goog-api-key"] ?? "");
    const model = url.split("/models/")[1]?.split(":")[0] ?? "";
    calls.push({ key, model });
    if (model === GEMINI_TTS_CHAIN[0]) return Promise.resolve(new Response("quota", { status: 429 }));
    return Promise.resolve(audioResponse());
  };
  const res = await requestGeminiVoiceWithPool({ text: "مرحبا", voiceId: "Aoede" } as any, ["KEY1", "KEY2"], mockFetcher, "", undefined, freshTtsPool());
  assertEquals(res.status, 200);
  assertEquals(calls.map((c) => `${c.key}/${c.model}`), [`KEY1/${GEMINI_TTS_CHAIN[0]}`, `KEY1/${GEMINI_TTS_CHAIN[1]}`]);
});

Deno.test("TTS pool: a key/model pair that answered 429 is skipped, not asked again", async () => {
  const pool = freshTtsPool();
  const calls: string[] = [];
  const fetcher: typeof fetch = (input, init) => {
    const key = String(((init as RequestInit)?.headers as Record<string, string>)["x-goog-api-key"]);
    const model = String(input).split("/models/")[1]?.split(":")[0] ?? "";
    calls.push(`${key}/${model}`);
    return Promise.resolve(model === "a" ? new Response("quota", { status: 429 }) : audioResponse());
  };
  const clock = () => 1_000;
  await requestGeminiVoiceWithPool({ text: "أ", voiceId: "Kore" } as any, ["K1"], fetcher, "", ["a", "b"], pool, clock);
  calls.length = 0;
  await requestGeminiVoiceWithPool({ text: "ب", voiceId: "Kore" } as any, ["K1"], fetcher, "", ["a", "b"], pool, clock);
  assertEquals(calls, ["K1/b"]);
});

Deno.test("TTS pool: every pair out of quota — no call at all, straight to the fallback", async () => {
  const pool = freshTtsPool();
  let calls = 0;
  const fetcher: typeof fetch = () => {
    calls++;
    return Promise.resolve(new Response("RESOURCE_EXHAUSTED GenerateRequestsPerDayPerProjectPerModel", { status: 429 }));
  };
  let t = 1_000;
  const first = await requestGeminiVoiceWithPool({ text: "أ", voiceId: "Kore" } as any, ["K1", "K2"], fetcher, "", ["m"], pool, () => t);
  assertEquals(first.status, 502);
  assertEquals(calls, 2);
  // Ten minutes later a daily quota is still gone: nothing is asked.
  t += 10 * 60_000;
  const next = await requestGeminiVoiceWithPool({ text: "ب", voiceId: "Kore" } as any, ["K1", "K2"], fetcher, "", ["m"], pool, () => t);
  assertEquals(next.status, 503);
  assertEquals(calls, 2);
  // A per-minute limit would have come back after a minute; a daily one after thirty.
  t += 25 * 60_000;
  await requestGeminiVoiceWithPool({ text: "ج", voiceId: "Kore" } as any, ["K1", "K2"], fetcher, "", ["m"], pool, () => t);
  assertEquals(calls > 2, true);
});

Deno.test("TTS pool: a model that hangs gives way to the lighter one, and is tried last next time", async () => {
  const calls: string[] = [];
  const fetcher = ((input: string, init: RequestInit) => {
    const model = String(input).split("/models/")[1].split(":")[0];
    calls.push(model);
    if (model !== GEMINI_TTS_CHAIN[0]) return Promise.resolve(audioResponse());
    return new Promise<Response>((_, reject) => init.signal!.addEventListener("abort", () => reject(init.signal!.reason)));
  }) as typeof fetch;
  const pool = freshTtsPool();
  const run = () => requestGeminiVoiceWithPool({ text: "مرحبا", voiceId: "Kore" }, ["K"], fetcher, "", [...GEMINI_TTS_CHAIN], pool, Date.now, 50);
  assertEquals((await run()).status, 200);
  assertEquals(calls, [GEMINI_TTS_CHAIN[0], GEMINI_TTS_CHAIN[1]]);
  assertEquals((await run()).status, 200);
  assertEquals(calls.at(-1), GEMINI_TTS_CHAIN[1]);
});

Deno.test("an attempt is shorter than the pool budget, so the next model gets its turn", () => {
  assert(ttsAttemptTimeoutMs("جملة") < 8_000);
  assertEquals(ttsAttemptTimeoutMs("ا".repeat(1200)), 7_000);
});

/** A 24 kHz mono WAV, as Groq answers. */
function groqWav(): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(44 + 4800);
  const v = new DataView(out.buffer);
  v.setUint32(0, 0x52494646);
  v.setUint32(8, 0x57415645);
  v.setUint32(12, 0x666d7420);
  v.setUint32(16, 16, true);
  v.setUint16(22, 1, true);
  v.setUint32(24, 24000, true);
  v.setUint16(34, 16, true);
  v.setUint32(36, 0x64617461);
  v.setUint32(40, 4800, true);
  return out;
}

Deno.test("Groq speaks when Gemini fails, on whichever key has quota, and keeps the rest of the reply", async () => {
  const groq: string[] = [];
  const fetcher = ((input: string, init: RequestInit) => {
    if (!String(input).includes("api.groq.com")) return Promise.resolve(new Response("busy", { status: 503 }));
    const key = String((init.headers as Record<string, string>).Authorization).slice(7);
    groq.push(key);
    return Promise.resolve(key === "spent" ? new Response("{}", { status: 429 }) : new Response(groqWav()));
  }) as typeof fetch;
  const say = (lock?: { provider: "groq" }) =>
    requestVoiceWithFallback({ text: "مرحبا", voiceId: "Kore", lock }, ["G"], null, fetcher, "", false, [], null, ["spent", "ok"]);
  for (const res of [await say(), await say(parseVoiceLock({ provider: "groq" }) as { provider: "groq" })]) {
    assertEquals([res.status, res.headers.get("X-Zad-Voice-Provider")], [200, "groq"]);
    await res.body?.cancel();
  }
  assertEquals(groq, ["spent", "ok", "spent", "ok"]);
});
