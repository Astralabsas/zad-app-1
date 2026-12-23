// ttsTail.ts — the voice stops where the text stops, checked by listening (2026-10-27).
//
// ttsTrim.ts guesses a tail from the clip's length and its pauses. The owner still heard Zad
// finish an Arabic sentence and then answer in another language: a tail that follows the words
// with no clear pause, or one short enough to stay under the length limit, passes that guess.
// So a clip long enough to carry a tail (tailCheckSeconds) is transcribed by Whisper with word
// timestamps, and cut at the first word in a script the text does not use, or at the first word
// past the text's own words. Whisper missing, slow or failing = the clip goes on to ttsTrim
// unchanged — this check can only shorten a clip, never lose one.

import { groqKeys } from "./keyPool.ts";
import { tailCheckSeconds, TTS_SAMPLE_RATE } from "./ttsTrim.ts";

const WHISPER_URL = "https://api.groq.com/openai/v1/audio/transcriptions";
const WHISPER_MODEL = "whisper-large-v3-turbo";
/** The customer is waiting for this sentence: a slow check is dropped, not waited for. */
// Time-boxed (was 3 s): a check slower than this costs the first audio more than the tail it might cut. */
export const TAIL_CHECK_TIMEOUT_MS = 1_500;
/** Telegram sends the voice in the background: nobody waits, so every clip is checked and Whisper gets longer. */
export const TELEGRAM_TAIL_CHECK = { timeoutMs: 8_000, everyClip: true } as const;
/** Kept after the text's last word, and the silence or noise past which it is worth cutting. */
const AFTER_LAST_WORD_S = 0.35;
const MIN_TRAILING_NOISE_S = 0.6;
const FADE_MS = 40;

export interface SpokenWord {
  word: string;
  start: number;
  end?: number;
}

type Script = "arabic" | "latin" | "other";

function scripts(text: string): Set<Script> {
  const out = new Set<Script>();
  for (const ch of text) {
    if (!/\p{L}/u.test(ch)) continue;
    out.add(/\p{Script=Arabic}/u.test(ch) ? "arabic" : /\p{Script=Latin}/u.test(ch) ? "latin" : "other");
  }
  return out;
}

function wordCount(text: string): number {
  return text.trim().split(/\s+/).filter((w) => /[\p{L}\p{N}]/u.test(w)).length;
}

function normalize(word: string): string {
  return word.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "").replace(/\u0640/g, "")
    .replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه");
}

/**
 * The words after the text in a script other than its last word's («this is voice» after Arabic
 * that names a brand in Latin letters), once the text's end was heard. Null when there are none.
 */
function trailingForeignStart(words: readonly SpokenWord[], textWords: readonly string[]): number | null {
  const last = textWords.at(-1);
  if (!last) return null;
  const lastScripts = scripts(last);
  if (!lastScripts.size) return null;
  const inText = new Set(textWords);
  let first = words.length;
  for (let i = words.length - 1; i >= 0; i--) {
    if (inText.has(normalize(words[i].word))) break;
    const s = scripts(words[i].word);
    if (!s.size) continue;
    if ([...s].some((x) => lastScripts.has(x))) break;
    first = i;
  }
  if (first === words.length || first === 0) return null;
  const heard = words.slice(0, first).map((w) => normalize(w.word)).filter(Boolean);
  return heard.at(-1) === last || heard.length >= textWords.length ? words[first].start : null;
}

/**
 * A noise with no words in it: cut shortly after the last word, only when that word is the
 * text's last one and about all of the text's words came before it.
 */
function trailingNoiseStart(words: readonly SpokenWord[], textWords: readonly string[], duration: number): number | null {
  const heard = words.filter((w) => normalize(w.word));
  const last = heard.at(-1);
  if (!last || last.end === undefined || duration - last.end <= MIN_TRAILING_NOISE_S) return null;
  if (normalize(last.word) !== textWords.at(-1)) return null;
  if (heard.length < textWords.length - Math.floor(textWords.length / 4)) return null;
  return last.end + AFTER_LAST_WORD_S;
}

/**
 * Where the tail starts, in seconds, or null when every word belongs to the text. A word is the
 * tail when its letters share no script with the text («Thank you» after Arabic) and half the
 * text was already heard, or when the words before it already cover the text with room to
 * spare — Whisper splits and joins Arabic words differently from how we count them, so a
 * quarter of slack (two words at least). Then a trailing run in another script than the text's
 * last word, and (when [duration] is given) a wordless noise after the last word.
 */
export function tailStartSeconds(words: readonly SpokenWord[], text: string, duration?: number): number | null {
  const own = scripts(text);
  const allowed = wordCount(text) + Math.max(2, Math.ceil(wordCount(text) * 0.25));
  let counted = 0;
  let ownHeard = 0;
  for (const w of words) {
    const s = scripts(w.word);
    // Only once half the text was heard in its own script: a Whisper that misread the whole
    // clip as another language must not cut it to nothing.
    const foreign = s.size > 0 && own.size > 0 && ![...s].some((x) => own.has(x));
    if (foreign && ownHeard >= Math.ceil(wordCount(text) / 2)) return w.start;
    if (/[\p{L}\p{N}]/u.test(w.word)) counted++;
    if (!foreign && s.size > 0) ownHeard++;
    if (counted > allowed) return w.start;
  }
  const textWords = text.trim().split(/\s+/).map(normalize).filter(Boolean);
  return trailingForeignStart(words, textWords) ??
    (duration === undefined ? null : trailingNoiseStart(words, textWords, duration));
}

/** The clip up to [seconds], with a short fade so the cut does not click. */
export function cutPcmAt(pcm: Uint8Array<ArrayBuffer>, seconds: number, sampleRate = TTS_SAMPLE_RATE): Uint8Array<ArrayBuffer> {
  const samples = new Int16Array(pcm.buffer, pcm.byteOffset, Math.floor(pcm.byteLength / 2));
  const cut = Math.max(0, Math.min(samples.length, Math.round(seconds * sampleRate)));
  const out = new Int16Array(cut);
  out.set(samples.subarray(0, cut));
  const fade = Math.min(cut, Math.round((sampleRate * FADE_MS) / 1000));
  for (let i = 0; i < fade; i++) {
    const idx = cut - fade + i;
    out[idx] = Math.round(out[idx] * (1 - (i + 1) / fade));
  }
  return new Uint8Array(out.buffer);
}

/** 16-bit mono PCM wrapped in a WAV header — what Whisper accepts. */
export function pcmToWav(pcm: Uint8Array, sampleRate = TTS_SAMPLE_RATE): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(44 + pcm.byteLength);
  const v = new DataView(out.buffer);
  const ascii = (at: number, s: string) => [...s].forEach((c, i) => v.setUint8(at + i, c.charCodeAt(0)));
  ascii(0, "RIFF");
  v.setUint32(4, 36 + pcm.byteLength, true);
  ascii(8, "WAVE");
  ascii(12, "fmt ");
  v.setUint32(16, 16, true);
  v.setUint16(20, 1, true);
  v.setUint16(22, 1, true);
  v.setUint32(24, sampleRate, true);
  v.setUint32(28, sampleRate * 2, true);
  v.setUint16(32, 2, true);
  v.setUint16(34, 16, true);
  ascii(36, "data");
  v.setUint32(40, pcm.byteLength, true);
  out.set(pcm, 44);
  return out;
}

/** A key that answered 429 is tried last until it rests: each refusal is a round trip out of the check's time. */
const coolingUntil = new Map<string, number>();
const KEY_REST_MS = 60_000;

/** Whisper's words with their start times, or null when it could not be asked. */
async function whisperWords(
  pcm: Uint8Array,
  keys: readonly string[],
  fetcher: typeof fetch,
  sampleRate: number,
  timeoutMs: number,
): Promise<SpokenWord[] | null> {
  const signal = AbortSignal.timeout(timeoutMs);
  const now = Date.now();
  const rests = (k: string) => Number((coolingUntil.get(k) ?? 0) > now);
  for (const key of [...keys].sort((a, b) => rests(a) - rests(b))) {
    const form = new FormData();
    form.append("file", new Blob([pcmToWav(pcm, sampleRate)], { type: "audio/wav" }), "zad.wav");
    form.append("model", WHISPER_MODEL);
    // No language on purpose: forced to Arabic, Whisper writes a foreign tail in Arabic letters.
    form.append("response_format", "verbose_json");
    form.append("timestamp_granularities[]", "word");
    try {
      const res = await fetcher(WHISPER_URL, { method: "POST", headers: { Authorization: `Bearer ${key}` }, body: form, signal });
      if (res.status === 401 || res.status === 403 || res.status === 429) {
        if (res.status === 429) coolingUntil.set(key, now + (Number(res.headers.get("Retry-After")) * 1000 || KEY_REST_MS));
        await res.body?.cancel();
        continue;
      }
      if (!res.ok) {
        await res.body?.cancel();
        return null;
      }
      const data = await res.json() as { words?: Array<{ word?: unknown; start?: unknown; end?: unknown }> };
      if (!Array.isArray(data.words)) return null;
      return data.words
        .filter((w) => typeof w.word === "string" && typeof w.start === "number")
        .map((w) => ({ word: w.word as string, start: w.start as number, end: typeof w.end === "number" ? w.end : undefined }));
    } catch (_e) {
      return null;
    }
  }
  return null;
}

/**
 * The clip without what was said after the text. Short clips (no room for a tail) are not sent
 * to Whisper at all, unless [everyClip].
 */
export async function cutSpokenTail(
  pcm: Uint8Array<ArrayBuffer>,
  text: string,
  keys: readonly string[] = groqKeys((n) => Deno.env.get(n)),
  fetcher: typeof fetch = fetch,
  sampleRate = TTS_SAMPLE_RATE,
  { timeoutMs = TAIL_CHECK_TIMEOUT_MS, everyClip = false }: { timeoutMs?: number; everyClip?: boolean } = {},
): Promise<Uint8Array<ArrayBuffer>> {
  const duration = pcm.byteLength / 2 / sampleRate;
  if (!keys.length || (!everyClip && duration <= tailCheckSeconds(text))) return pcm;
  const words = await whisperWords(pcm, keys, fetcher, sampleRate, timeoutMs);
  if (!words) return pcm;
  const start = tailStartSeconds(words, text, duration);
  if (start === null || start <= 0 || start >= duration) return pcm;
  console.warn(`[ttsTail] cut a spoken tail at ${start.toFixed(2)}s of ${duration.toFixed(2)}s`);
  return cutPcmAt(pcm, start, sampleRate);
}
