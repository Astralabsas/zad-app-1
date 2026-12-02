// One voice for the whole reply (owner 2026-12-02): once the first chunk chose a provider and
// model, the rest of the reply never switches; a failing chunk retries the same voice.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { parseVoiceLock, pcmRateFromMime, requestVoiceWithFallback, validateVoicePayload } from "./voice.ts";

const AZURE = { key: "AZ", region: "westeurope" };
const SECOND = "gemini-3.8-flash-lite-tts";

function gemini(mime?: string): Response {
  return new Response(JSON.stringify({
    candidates: [{ content: { parts: [{ inlineData: { data: btoa("pcm!"), ...(mime ? { mimeType: mime } : {}) } }] } }],
  }), { status: 200 });
}

function router(geminiAnswer: (model: string, nth: number) => Response) {
  const calls = { models: [] as string[], azure: 0 };
  const fetcher: typeof fetch = (input) => {
    const url = String(input);
    if (url.includes("generativelanguage.googleapis.com")) {
      const model = /models\/([^:]+):/.exec(url)![1];
      calls.models.push(model);
      return Promise.resolve(geminiAnswer(model, calls.models.length));
    }
    calls.azure++;
    return Promise.resolve(new Response(new Uint8Array([1, 2, 3, 4])));
  };
  return { fetcher, calls };
}

const base = { text: "أهلاً بيك", voiceId: "Aoede" };

Deno.test("a locked Gemini chunk uses only the locked model, and says which model spoke", async () => {
  const { fetcher, calls } = router(() => gemini());
  const res = await requestVoiceWithFallback({ ...base, lock: { provider: "gemini", model: SECOND } }, ["G1"], AZURE, fetcher);
  assertEquals(res.status, 200);
  assertEquals(calls.models, [SECOND]);
  assertEquals(res.headers.get("X-Zad-Voice-Model"), SECOND);
  assertEquals(res.headers.get("X-Zad-Voice-Provider"), "gemini");
});

Deno.test("a locked chunk that fails once is retried on the same voice and succeeds", async () => {
  const { fetcher, calls } = router((_m, nth) => (nth === 1 ? new Response("boom", { status: 500 }) : gemini()));
  const res = await requestVoiceWithFallback({ ...base, lock: { provider: "gemini", model: SECOND } }, ["G1"], AZURE, fetcher);
  assertEquals(res.status, 200);
  assertEquals(calls.azure, 0);
  assert(calls.models.every((m) => m === SECOND));
});

Deno.test("a reply that started on Azure stays on Azure even when Gemini is healthy", async () => {
  const { fetcher, calls } = router(() => gemini());
  const res = await requestVoiceWithFallback({ ...base, lock: { provider: "azure" } }, ["G1"], AZURE, fetcher);
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("X-Zad-Voice-Provider"), "azure");
  assertEquals(calls.models.length, 0);
});

Deno.test("the lock a client sends is validated: unknown models and providers are dropped", () => {
  assertEquals(parseVoiceLock({ provider: "gemini", model: SECOND }), { provider: "gemini", model: SECOND });
  assertEquals(parseVoiceLock({ provider: "azure" }), { provider: "azure" });
  assertEquals(parseVoiceLock({ provider: "gemini", model: "evil-model" }), undefined);
  assertEquals(parseVoiceLock({ provider: "other" }), undefined);
  assertEquals(parseVoiceLock("x"), undefined);
  assertEquals(validateVoicePayload({ text: "أهلاً", voice_lock: { provider: "azure" } })?.lock, { provider: "azure" });
  assertEquals(validateVoicePayload({ text: "أهلاً" })?.lock, undefined);
});

Deno.test("the PCM rate is read from Gemini's mime type, 24 kHz when it says nothing usable", () => {
  assertEquals(pcmRateFromMime("audio/L16;codec=pcm;rate=16000"), 16000);
  assertEquals(pcmRateFromMime("audio/L16;rate=24000"), 24000);
  assertEquals(pcmRateFromMime(undefined), 24000);
  assertEquals(pcmRateFromMime("audio/pcm"), 24000);
  assertEquals(pcmRateFromMime("audio/L16;rate=999999"), 24000);
});

Deno.test("the response carries the rate Gemini reported", async () => {
  const { fetcher } = router(() => gemini("audio/L16;codec=pcm;rate=16000"));
  const res = await requestVoiceWithFallback(base, ["G1"], AZURE, fetcher);
  assertEquals(res.headers.get("X-Zad-Voice-Rate"), "16000");
  const plain = router(() => gemini());
  assertEquals((await requestVoiceWithFallback(base, ["G1"], AZURE, plain.fetcher)).headers.get("X-Zad-Voice-Rate"), "24000");
});

// Last on purpose (this one and the next): 429s put the key's pairs on cooldown in this module's shared pool.
Deno.test("a locked Gemini chunk that keeps failing never falls to Azure or another model", async () => {
  const { fetcher, calls } = router(() => new Response("quota", { status: 429 }));
  const res = await requestVoiceWithFallback({ ...base, lock: { provider: "gemini", model: SECOND } }, ["G1"], AZURE, fetcher);
  assertEquals(res.status, 502);
  assertEquals(calls.azure, 0);
  assert(calls.models.length >= 2, "retried on the same voice");
  assert(calls.models.every((m) => m === SECOND), "no other model was tried");
});

Deno.test("without a lock (the next reply) the old fallback still reaches Azure", async () => {
  const { fetcher, calls } = router(() => new Response("quota", { status: 429 }));
  const res = await requestVoiceWithFallback(base, ["G1"], AZURE, fetcher);
  assertEquals(res.headers.get("X-Zad-Voice-Provider"), "azure");
  assertEquals(calls.azure, 1);
});
