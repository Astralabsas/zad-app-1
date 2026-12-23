import { assert, assertEquals } from "jsr:@std/assert@1";
import { groqSaudiPcm, splitForGroq, wavToPcm24k } from "./groqVoice.ts";
import { runVoiceChain, type VoiceChainStore } from "./voiceChain.ts";
import { requestVoiceWithFallback } from "../zad-core-intelligence/voice.ts";
import { synthesizeVoiceWithFallback } from "../zad-telegram-bot/voiceFallback.ts";

function wav(pcm: Uint8Array, rate = 24000): Uint8Array<ArrayBuffer> {
  const h = new DataView(new ArrayBuffer(44));
  h.setUint32(0, 0x52494646); h.setUint32(8, 0x57415645); h.setUint32(12, 0x666d7420);
  h.setUint32(16, 16, true); h.setUint16(20, 1, true); h.setUint16(22, 1, true); h.setUint32(24, rate, true);
  h.setUint16(34, 16, true); h.setUint32(36, 0x64617461); h.setUint32(40, pcm.length, true);
  const out = new Uint8Array(new ArrayBuffer(44 + pcm.length));
  out.set(new Uint8Array(h.buffer)); out.set(pcm, 44);
  return out;
}
const PCM = new Uint8Array([1, 2, 3, 4]);

Deno.test("request shape and WAV header stripped", async () => {
  let req: { url: string; auth: string | null; body: Record<string, unknown> } | null = null;
  const f = ((u: string, init: RequestInit) => {
    req = { url: u, auth: new Headers(init.headers).get("Authorization"), body: JSON.parse(String(init.body)) };
    return Promise.resolve(new Response(wav(PCM) as BodyInit));
  }) as unknown as typeof fetch;
  const r = await groqSaudiPcm("مرحبا", "female", "gsk_x", f);
  assertEquals(r.ok && [...r.value], [1, 2, 3, 4]);
  assertEquals(req!.url, "https://api.groq.com/openai/v1/audio/speech");
  assertEquals(req!.auth, "Bearer gsk_x");
  assertEquals(req!.body, { model: "canopylabs/orpheus-arabic-saudi", input: "مرحبا", voice: "noura", response_format: "wav", sample_rate: 24000 });
});

Deno.test("429 keeps Retry-After; wrong rate and long text fail without a call", async () => {
  const f429 = (() => Promise.resolve(new Response("", { status: 429, headers: { "Retry-After": "90" } }))) as unknown as typeof fetch;
  assertEquals(await groqSaudiPcm("a", "male", "k", f429), { ok: false, status: 429, retryAfterSec: 90 });
  assertEquals(wavToPcm24k(wav(PCM, 16000)), null);
  let calls = 0;
  const f = (() => { calls++; return Promise.resolve(new Response(wav(PCM) as BodyInit)); }) as unknown as typeof fetch;
  assertEquals((await groqSaudiPcm("كلمة ".repeat(400), "female", "k", f)).ok, false);
  assertEquals(calls, 0);
  assert(splitForGroq("جملة أولى. ".repeat(60)).every((c) => c.length <= 200));
});

Deno.test("429 cools groq_saudi in the chain", async () => {
  const cool = new Map<string, number>();
  const store: VoiceChainStore = {
    cooledUntil: () => Promise.resolve(new Map(cool)),
    record: (id, _ok, until) => { if (until) cool.set(id, until); return Promise.resolve(); },
  };
  const f429 = (() => Promise.resolve(new Response("", { status: 429, headers: { "Retry-After": "90" } }))) as unknown as typeof fetch;
  const steps = [{ id: "groq_saudi", run: () => groqSaudiPcm("a", "female", "k", f429) }, { id: "azure", run: () => Promise.resolve({ ok: true as const, value: PCM }) }];
  assertEquals((await runVoiceChain(steps, store, () => 1000))?.id, "azure");
  assertEquals(cool.get("groq_saudi"), 1000 + 90_000);
});

// Order: record which host each call hits.
function hosts() {
  const seen: string[] = [];
  const f = ((u: string) => {
    seen.push(new URL(u).host);
    if (u.includes("groq")) return Promise.resolve(new Response(wav(PCM) as BodyInit));
    return Promise.resolve(new Response("", { status: 500 }));
  }) as unknown as typeof fetch;
  return { seen, f };
}
const azure = { key: "k", region: "westeurope" };

Deno.test("app chain: Saudi account hears Groq first, others after Gemini", async () => {
  for (const [country, first] of [["SA", "api.groq.com"], ["EG", "generativelanguage.googleapis.com"]] as const) {
    const { seen, f } = hosts();
    const res = await requestVoiceWithFallback({ text: "مرحبا", voiceId: "Aoede", country } as never, ["g"], azure, f, "", false, [], null, "gk");
    assertEquals(seen[0], first);
    assertEquals(res.headers.get("X-Zad-Voice-Provider"), "groq");
  }
});

Deno.test("telegram chain: Saudi first, no key = no Groq call", async () => {
  const { seen, f } = hosts();
  const r = await synthesizeVoiceWithFallback("مرحبا", ["g"], azure, f, { country: "SA" }, null, "gk");
  assertEquals([seen[0], r.via], ["api.groq.com", "groq"]);
  const n = hosts();
  await synthesizeVoiceWithFallback("مرحبا", ["g"], azure, n.f, { country: "SA" }, null, "");
  assert(!n.seen.includes("api.groq.com"));
});

Deno.test("a hanging Groq request is dropped so the chain can go on", async () => {
  const hang = ((_u: string, init?: RequestInit) =>
    new Promise((_, no) => init?.signal?.addEventListener("abort", () => no(init.signal!.reason)))) as unknown as typeof fetch;
  const alive = setInterval(() => {}, 1000);
  const name = await groqSaudiPcm("مرحبا", "female", "k", hang, 20).catch((e) => (e as Error).name);
  clearInterval(alive);
  assertEquals(name, "TimeoutError");
});
