// groqVoice.ts — Groq-hosted Orpheus Arabic Saudi TTS as a voice-chain step (plan 1.17).
// $40 per 1M chars. Docs: max 200 chars per request, voices Abdullah/Fahad/Sultan/Lulwa/Noura/Aisha.
// Returns raw PCM 16-bit mono 24 kHz, the same as Gemini/Azure, so callers need no change.
import type { StepResult } from "./voiceChain.ts";

export const GROQ_TTS_MODEL = "canopylabs/orpheus-arabic-saudi";
export const GROQ_MAX_CHARS = 200;
/** shortcut: long text skips Groq (Azure speaks it) instead of paying for many sequential calls; raise if replies need it. */
export const GROQ_MAX_CHUNKS = 4;
const RATE = 24000;
/** The whole call: Saudi accounts hear Groq first, so a hanging request must hand over to Gemini. */
const TIMEOUT_MS = 6_000;

export function splitForGroq(text: string): string[] {
  const out: string[] = [];
  let cur = "";
  for (const part of text.replace(/\s+/g, " ").trim().split(/(?<=[.!?؟،,؛;])\s*/u)) {
    for (let p = part; p; p = p.slice(GROQ_MAX_CHARS)) {
      const piece = p.slice(0, GROQ_MAX_CHARS);
      if (cur && (cur + " " + piece).length > GROQ_MAX_CHARS) { out.push(cur); cur = ""; }
      cur = cur ? cur + " " + piece : piece;
    }
  }
  if (cur) out.push(cur);
  return out;
}

/** WAV bytes -> PCM bytes; null if not 16-bit mono at 24 kHz. */
export function wavToPcm24k(wav: Uint8Array): Uint8Array | null {
  const v = new DataView(wav.buffer, wav.byteOffset, wav.byteLength);
  if (wav.byteLength < 44 || v.getUint32(0) !== 0x52494646) return null; // "RIFF"
  let pos = 12, ok = false;
  while (pos + 8 <= wav.byteLength) {
    const id = v.getUint32(pos), size = v.getUint32(pos + 4, true);
    if (id === 0x666d7420) { // "fmt "
      ok = v.getUint16(pos + 10, true) === 1 && v.getUint32(pos + 12, true) === RATE && v.getUint16(pos + 22, true) === 16;
    } else if (id === 0x64617461) { // "data"; streamed WAVs may say 0xFFFFFFFF
      return ok ? wav.subarray(pos + 8, Math.min(wav.byteLength, pos + 8 + size)) : null;
    }
    pos += 8 + size + (size & 1);
  }
  return null;
}

export async function groqSaudiPcm(
  text: string,
  gender: "female" | "male",
  key: string,
  fetcher: typeof fetch = fetch,
  timeoutMs = TIMEOUT_MS,
): Promise<StepResult<Uint8Array>> {
  const chunks = splitForGroq(text);
  if (!chunks.length || chunks.length > GROQ_MAX_CHUNKS) return { ok: false, status: null, error: "text_length" };
  const parts: Uint8Array[] = [];
  const signal = AbortSignal.timeout(timeoutMs);
  for (const input of chunks) {
    const res = await fetcher("https://api.groq.com/openai/v1/audio/speech", {
      method: "POST",
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify({ model: GROQ_TTS_MODEL, input, voice: gender === "male" ? "abdullah" : "noura", response_format: "wav", sample_rate: RATE }),
      signal,
    });
    if (!res.ok) {
      // The code says who has to act: "model_terms_required" is the owner's click, "http_400" says nothing.
      const code = (await res.json().catch(() => null))?.error?.code;
      return {
        ok: false, status: res.status, retryAfterSec: Number(res.headers.get("Retry-After")) || undefined,
        ...(typeof code === "string" ? { error: code.slice(0, 60) } : {}),
      };
    }
    const pcm = wavToPcm24k(new Uint8Array(await res.arrayBuffer()));
    if (!pcm?.byteLength) return { ok: false, status: null, error: "bad_wav" };
    parts.push(pcm);
  }
  const all = new Uint8Array(parts.reduce((n, p) => n + p.byteLength, 0));
  let o = 0;
  for (const p of parts) { all.set(p, o); o += p.byteLength; }
  return { ok: true, value: all };
}
