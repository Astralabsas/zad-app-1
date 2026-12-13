import { assert, assertEquals } from "jsr:@std/assert@1";
import { decideOpsAlert } from "../_shared/opsAlert.ts";
import { synthesizeVoiceWithFallback } from "./voiceFallback.ts";

const azure = { key: "k", region: "westeurope" };
const pcmBytes = new Uint8Array(4800);

function fakeFetch(azureStatus: number) {
  const calls: string[] = [];
  const f = ((url: string | URL | Request) => {
    const u = String(url);
    calls.push(u);
    if (u.includes("generativelanguage.googleapis.com")) return Promise.resolve(new Response("{}", { status: 503 }));
    return Promise.resolve(new Response(azureStatus === 200 ? pcmBytes : "no", { status: azureStatus }));
  }) as typeof fetch;
  return { f, calls };
}

Deno.test("Gemini down, Azure configured: Azure PCM is returned", async () => {
  const { f, calls } = fakeFetch(200);
  const r = await synthesizeVoiceWithFallback("إزيك يا حبيبي", ["g1"], azure, f);
  assertEquals(r.via, "azure");
  assertEquals(r.pcm?.byteLength, 4800);
  assert(calls.some((u) => u.includes("tts.speech.microsoft.com")));
});

Deno.test("Gemini and Azure both fail: nothing, so the text reply stands", async () => {
  const { f } = fakeFetch(500);
  const r = await synthesizeVoiceWithFallback("إزيك", ["g1"], azure, f);
  assertEquals(r, { pcm: null, via: "none" });
});

Deno.test("Gemini down and Azure not configured: no Azure call", async () => {
  const { f, calls } = fakeFetch(200);
  const r = await synthesizeVoiceWithFallback("إزيك", ["g1"], null, f);
  assertEquals(r.via, "none");
  assert(!calls.some((u) => u.includes("microsoft")));
});

Deno.test("ops alert: recent voice fallback alerts the owner, old one does not", () => {
  const now = new Date("2026-12-13T12:00:00Z");
  const recent = decideOpsAlert({ voiceFallback: { at: "2026-12-13T11:00:00Z", via: "azure" }, now });
  assertEquals(recent.alert, true);
  assertEquals(recent.reason, "voice_fallback");
  assertEquals(decideOpsAlert({ voiceFallback: { at: "2026-12-13T01:00:00Z", via: "none" }, now }).alert, false);
});
