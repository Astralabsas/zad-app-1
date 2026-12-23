import { assert, assertEquals } from "jsr:@std/assert@1";
import { cutSpokenTail, pcmToWav, tailStartSeconds, TELEGRAM_TAIL_CHECK } from "./ttsTail.ts";
import { TTS_SAMPLE_RATE } from "./ttsTrim.ts";

const SR = TTS_SAMPLE_RATE;
const TEXT = "صباح الخير يا قمر، متنساش تفطر وتاخد دواك"; // 8 words

const words = (list: string): Array<{ word: string; start: number }> =>
  list.split(" ").map((word, i) => ({ word, start: i * 0.5 }));

function tone(seconds: number): Uint8Array<ArrayBuffer> {
  const out = new Int16Array(Math.round(seconds * SR));
  for (let i = 0; i < out.length; i++) out[i] = Math.round(8000 * Math.sin((2 * Math.PI * 220 * i) / SR));
  return new Uint8Array(out.buffer);
}

const secondsOf = (pcm: Uint8Array) => pcm.byteLength / 2 / SR;

function whisper(answer: Array<{ word: string; start: number }> | null, status = 200) {
  const calls: string[] = [];
  const fetcher = ((_url: string, init: RequestInit) => {
    calls.push(String((init.headers as Record<string, string>).Authorization));
    return Promise.resolve(answer === null ? new Response("{}", { status }) : Response.json({ words: answer }, { status }));
  }) as typeof fetch;
  return { fetcher, calls };
}

Deno.test("the owner's case: an Arabic sentence and then an answer in another language", () => {
  const heard = words("صباح الخير يا قمر متنساش تفطر وتاخد دواك Thank you for listening");
  assertEquals(tailStartSeconds(heard, TEXT), 4);
});

Deno.test("the text alone, or with Whisper splitting a word or two, has no tail", () => {
  assertEquals(tailStartSeconds(words("صباح الخير يا قمر متنساش تفطر وتاخد دواك"), TEXT), null);
  assertEquals(tailStartSeconds(words("صباح ال خير يا قمر متنساش تفطر و تاخد دواك"), TEXT), null);
});

Deno.test("an Arabic tail with nothing foreign in it is cut once the words run past the text", () => {
  const heard = words("صباح الخير يا قمر متنساش تفطر وتاخد دواك وده كان صوت زاد من جوجل شكرا");
  const start = tailStartSeconds(heard, TEXT);
  assert(start !== null && start >= 4.5, String(start));
});

Deno.test("a Whisper that heard the whole clip as another language does not cut it to nothing", () => {
  assertEquals(tailStartSeconds(words("Sabah el kheir ya amar matensash teftar"), TEXT), null);
});

Deno.test("a text with a brand in Latin letters keeps it", () => {
  assertEquals(tailStartSeconds(words("اشتراك Netflix اتجدد النهارده"), "اشتراك Netflix اتجدد النهارده"), null);
});

Deno.test("the clip is cut at the tail, through Whisper's word times", async () => {
  const pcm = tone(8);
  const { fetcher } = whisper(words("صباح الخير يا قمر متنساش تفطر وتاخد دواك Thank you"));
  const out = await cutSpokenTail(pcm, TEXT, ["k"], fetcher);
  assertEquals(secondsOf(out), 4);
});

Deno.test("a short clip is never sent to Whisper, and no key means no check", async () => {
  const { fetcher, calls } = whisper([]);
  const short = tone(2);
  assertEquals(await cutSpokenTail(short, TEXT, ["k"], fetcher), short);
  const long = tone(8);
  assertEquals(await cutSpokenTail(long, TEXT, [], fetcher), long);
  assertEquals(calls.length, 0);
});

Deno.test("Whisper failing leaves the clip whole; a refused key tries the next", async () => {
  const pcm = tone(8);
  assertEquals(await cutSpokenTail(pcm, TEXT, ["k"], whisper(null, 500).fetcher), pcm);
  let n = 0;
  const fetcher = (() => {
    n++;
    return Promise.resolve(n === 1 ? new Response("{}", { status: 401 }) : Response.json({ words: words("صباح الخير يا قمر متنساش تفطر وتاخد دواك Merci") }));
  }) as typeof fetch;
  assertEquals(secondsOf(await cutSpokenTail(pcm, TEXT, ["bad", "good"], fetcher)), 4);
  assertEquals(n, 2);
});

Deno.test("the WAV header says 24 kHz, 16-bit mono", () => {
  const wav = pcmToWav(new Uint8Array(10));
  const v = new DataView(wav.buffer);
  assertEquals(new TextDecoder().decode(wav.slice(0, 4)), "RIFF");
  assertEquals(v.getUint32(24, true), SR);
  assertEquals(v.getUint16(34, true), 16);
  assertEquals(v.getUint32(40, true), 10);
});

const BRAND = "اشتراك Netflix اتجدد النهارده";

Deno.test("Telegram waits longer for Whisper than the app does", async () => {
  const pcm = tone(8);
  const slow = ((_u: string, init: RequestInit) =>
    new Promise<Response>((resolve, reject) => {
      const t = setTimeout(() => resolve(Response.json({ words: words("صباح الخير يا قمر متنساش تفطر وتاخد دواك Merci") })), 1_800);
      init.signal?.addEventListener("abort", () => (clearTimeout(t), reject(new DOMException("slow", "TimeoutError"))));
    })) as typeof fetch;
  assertEquals(await cutSpokenTail(pcm, TEXT, ["k"], slow), pcm);
  assertEquals(secondsOf(await cutSpokenTail(pcm, TEXT, ["k"], slow, SR, TELEGRAM_TAIL_CHECK)), 4);
});

Deno.test("Telegram checks a clip shorter than the app's threshold", async () => {
  const pcm = tone(4);
  const heard = words("صباح الخير يا قمر Thank you").map((w, i) => ({ ...w, start: i * 0.5 }));
  const { fetcher, calls } = whisper(heard);
  assertEquals(await cutSpokenTail(pcm, TEXT, ["k"], fetcher), pcm);
  assertEquals(calls.length, 0);
  assertEquals(secondsOf(await cutSpokenTail(pcm, TEXT, ["k"], fetcher, SR, TELEGRAM_TAIL_CHECK)), 2);
});

Deno.test("an English tail is cut even when the text names a brand in Latin letters", () => {
  assertEquals(tailStartSeconds(words("اشتراك Netflix اتجدد النهارده this is"), BRAND), 2);
});

Deno.test("a brand at the end heard in Arabic letters is not taken for a tail", () => {
  assertEquals(tailStartSeconds(words("اشتركت في نتفليكس"), "اشتركت في Netflix"), null);
});

const timed = (list: string) => words(list).map((w) => ({ ...w, end: w.start + 0.4 }));

Deno.test("a noise with no words after the last word is cut shortly after it", async () => {
  const heard = timed("صباح الخير يا قمر متنساش تفطر وتاخد دواك"); // ends at 3.9
  assertEquals(tailStartSeconds(heard, TEXT, 6), 3.9 + 0.35);
  const out = await cutSpokenTail(tone(6), TEXT, ["k"], whisper(heard).fetcher);
  assertEquals(secondsOf(out), 4.25);
});

Deno.test("a noise is left alone unless the whole text was surely heard", () => {
  assertEquals(tailStartSeconds(timed("صباح الخير يا قمر متنساش تفطر"), TEXT, 6), null);
  // Split words reach the text's count before its end: the last word was not heard.
  assertEquals(tailStartSeconds(timed("صباح ال خير يا قمر متنساش تفطر و"), TEXT, 6), null);
  assertEquals(tailStartSeconds(timed("دواك"), TEXT, 6), null);
});

Deno.test("a normal clip is untouched", async () => {
  const pcm = tone(4.3);
  const heard = timed("صباح الخير يا قمر متنساش تفطر وتاخد دواك");
  assertEquals(await cutSpokenTail(pcm, TEXT, ["k"], whisper(heard).fetcher, SR, TELEGRAM_TAIL_CHECK), pcm);
});

Deno.test("a key at 429 is tried last on the next sentence", async () => {
  const seen: string[] = [];
  const fetcher = ((_u: string, init: RequestInit) => {
    const key = String((init.headers as Record<string, string>).Authorization).slice(7);
    seen.push(key);
    return Promise.resolve(key === "spent" ? new Response("{}", { status: 429 }) : Response.json({ words: [] }));
  }) as typeof fetch;
  await cutSpokenTail(tone(8), TEXT, ["spent", "fresh"], fetcher);
  await cutSpokenTail(tone(8), TEXT, ["spent", "fresh"], fetcher);
  assertEquals(seen, ["spent", "fresh", "fresh"]);
});
