// Records Zad's alarm sounds and spoken clips once, for android res/raw.
// Runs in .github/workflows/alarm-voices.yml (the TTS keys live only there).
// Every line is asked of Gemini once: a miss fails the job, it is never retried in a loop.
import { synthesizeAlertPcm } from "../functions/zad-telegram-bot/voiceAlert.ts";

const RATE = 24000;
const OUT = Deno.args[0] ?? "alarm_voices";
const PEAK = 0.84; // -1.5 dBFS before Vorbis; the decoded peak is checked at -1.

type Lang = "eg" | "sa" | "en" | "tr";
const LANGS: Lang[] = ["eg", "sa", "en", "tr"];
const COUNTRY: Record<Lang, string | null> = { eg: "EG", sa: "SA", en: null, tr: null };
const WHISPER: Record<Lang, string> = { eg: "ar", sa: "ar", en: "en", tr: "tr" };

const LINES = {
  medicine: {
    emotion: "caring",
    eg: "معاد الدوا جه دلوقتي. بالشفا إن شاء الله.",
    sa: "حان وقت الدواء. بالشفاء إن شاء الله.",
    en: "It's time for your medicine. Take care.",
    tr: "İlaç vaktin geldi. Geçmiş olsun.",
  },
  prayer: {
    emotion: "tender",
    eg: "وقت الصلاة دخل. يلا نصلّي، وتقبّل الله.",
    sa: "حان وقت الصلاة. يلا نصلّي، وتقبّل الله.",
    en: "It's time to pray. May it be accepted.",
    tr: "Namaz vakti girdi. Allah kabul etsin.",
  },
  shortage: {
    emotion: "warm",
    eg: "في حاجات في البيت قرّبت تخلص. التفاصيل على زاد.",
    sa: "فيه أغراض في البيت قرّبت تخلص. التفاصيل في زاد.",
    en: "A few things at home are running out. The details are in Zad.",
    tr: "Evde birkaç şey bitmek üzere. Ayrıntılar Zad'da.",
  },
  appointment: {
    emotion: "caring",
    eg: "عندك معاد قرّب. التفاصيل على زاد.",
    sa: "عندك موعد قريب. التفاصيل في زاد.",
    en: "You have an appointment soon. The details are in Zad.",
    tr: "Yaklaşan bir randevun var. Ayrıntılar Zad'da.",
  },
} as const;
type Moment = keyof typeof LINES;

// ── sound ────────────────────────────────────────────────────────────────
const silence = (s: number) => new Float32Array(Math.round(s * RATE));

function join(...parts: Float32Array[]): Float32Array {
  const out = new Float32Array(parts.reduce((n, p) => n + p.length, 0));
  let at = 0;
  for (const p of parts) {
    out.set(p, at);
    at += p.length;
  }
  return out;
}

function scaleTo(x: Float32Array, peak: number): Float32Array {
  let max = 0;
  for (const v of x) max = Math.max(max, Math.abs(v));
  return max === 0 ? x : x.map((v) => v * peak / max);
}

// Soft square (odd harmonics 1,3,5,7 at 1/n), short attack and release so nothing clicks.
function note(freq: number, seconds: number): Float32Array {
  const out = silence(seconds);
  const attack = 0.008 * RATE, release = 0.035 * RATE;
  for (let i = 0; i < out.length; i++) {
    let v = 0;
    for (const n of [1, 3, 5, 7]) v += Math.sin(2 * Math.PI * freq * n * i / RATE) / n;
    const env = Math.min(1, i / attack, (out.length - 1 - i) / release) * (1 - 0.25 * i / out.length);
    out[i] = v * env;
  }
  return out;
}

const BAR = scaleTo(
  join(
    note(523.25, 0.16), silence(0.04), note(659.26, 0.16), silence(0.04),
    note(783.99, 0.16), silence(0.04), note(783.99, 0.35), silence(0.3),
  ),
  PEAK,
);

const bars = (...gains: number[]) => join(...gains.map((g) => BAR.map((v) => v * g)));

function chime(): Float32Array {
  const out = silence(0.9);
  for (const [freq, start] of [[783.99, 0], [1046.5, 0.22]]) {
    const from = Math.round(start * RATE);
    for (let i = from; i < out.length; i++) {
      const t = (i - from) / RATE;
      let v = 0;
      for (const [ratio, amp, decay] of [[1, 1, 5], [2.76, 0.4, 9], [5.4, 0.15, 14]]) {
        v += amp * Math.sin(2 * Math.PI * freq * ratio * t) * Math.exp(-decay * t);
      }
      out[i] += v * Math.min(1, t / 0.005, (out.length - 1 - i) / (0.05 * RATE));
    }
  }
  return scaleTo(out, 0.3);
}

async function ffmpeg(args: string[], input?: Uint8Array): Promise<Uint8Array> {
  const child = new Deno.Command("ffmpeg", {
    args: ["-hide_banner", "-loglevel", "error", ...args],
    stdin: input ? "piped" : "null",
    stdout: "piped",
    stderr: "piped",
  }).spawn();
  const done = child.output();
  if (input) {
    const writer = child.stdin.getWriter();
    await writer.write(input);
    await writer.close();
  }
  const { code, stdout, stderr } = await done;
  if (code !== 0) throw new Error(`ffmpeg: ${new TextDecoder().decode(stderr).slice(0, 300)}`);
  return stdout;
}

const RAW = ["-f", "s16le", "-ar", String(RATE), "-ac", "1"];

const toS16 = (x: Float32Array) =>
  new Uint8Array(Int16Array.from(x, (v) => Math.round(Math.max(-1, Math.min(1, v)) * 32767)).buffer);

const fromS16 = (b: Uint8Array) =>
  Float32Array.from(new Int16Array(b.slice(0, b.length - b.length % 2).buffer), (v) => v / 32768);

// Loud and clean on a phone speaker, with the silence around the words cut.
async function polish(pcm: Uint8Array): Promise<Float32Array> {
  const out = fromS16(
    await ffmpeg([
      ...RAW, "-i", "pipe:0", "-af",
      "highpass=f=90,acompressor=threshold=-20dB:ratio=4:attack=5:release=120:makeup=4,alimiter=limit=0.84:level=false",
      ...RAW, "pipe:1",
    ], pcm),
  );
  let first = 0, last = out.length - 1;
  while (first < last && Math.abs(out[first]) < 0.01) first++;
  while (last > first && Math.abs(out[last]) < 0.01) last--;
  return scaleTo(out.slice(Math.max(0, first - 0.05 * RATE), Math.min(out.length, last + 0.15 * RATE)), PEAK);
}

// ── checks ───────────────────────────────────────────────────────────────
function normalise(text: string, lang: Lang): string[] {
  return text.toLocaleLowerCase(lang === "tr" ? "tr" : "en")
    .normalize("NFD").replace(/\p{M}/gu, "")
    .replace(/ٱ/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي")
    .replace(/['’]/g, "").replace(/[^\p{L}\p{N}]+/gu, " ").trim().split(" ").filter(Boolean);
}

// One letter apart is the same word: the transcriber writes «الدواء» for «الدوا», «ميعاد» for «معاد».
function near(a: string, b: string): boolean {
  if (a === b) return true;
  if (Math.min(a.length, b.length) < 3 || Math.abs(a.length - b.length) > 1) return false;
  let i = 0;
  while (a[i] === b[i]) i++;
  return [[1, 1], [1, 0], [0, 1]].some(([x, y]) => a.slice(i + x) === b.slice(i + y));
}

function matched(line: string, heard: string, lang: Lang): number {
  const pool = normalise(heard, lang);
  const want = normalise(line, lang);
  let hit = 0;
  for (const w of want) {
    const i = pool.findIndex((h) => near(h, w));
    if (i >= 0) {
      hit++;
      pool.splice(i, 1);
    }
  }
  return hit / want.length;
}

// The TTS tail check needs a Groq key the repo does not have, so the transcript is Gemini's own,
// asked without the expected line.
async function transcribe(path: string, lang: Lang): Promise<string> {
  const bytes = await Deno.readFile(path);
  let status = 0;
  for (const model of ["gemini-flash-lite-latest", "gemini-flash-latest"]) {
    for (const key of keys) {
      // A slow or dead model: the next one, the recording is already paid for.
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({
          contents: [{
            parts: [
              { text: `Transcribe this ${WHISPER[lang]} audio verbatim, every word you hear. Output only the words.` },
              { inlineData: { mimeType: "audio/ogg", data: btoa(String.fromCharCode(...bytes)) } },
            ],
          }],
        }),
        signal: AbortSignal.timeout(60_000),
      }).catch(() => null);
      status = res?.status ?? 0;
      if (!res?.ok) {
        await res?.body?.cancel();
        continue;
      }
      const data = await res.json();
      return (data?.candidates?.[0]?.content?.parts ?? []).map((p: { text?: string }) => p.text ?? "").join(" ");
    }
  }
  throw new Error(`transcript ${status}`);
}

const failures: string[] = [];
let total = 0;

async function save(name: string, samples: Float32Array, maxSeconds: number, say?: { line: string; lang: Lang }) {
  const path = `${OUT}/${name}.ogg`;
  let seconds = 0, peak = 0, mean = 0, gain = 1;
  // Vorbis may overshoot: encode again a little quieter (no new recording).
  for (let round = 0; round < 3; round++) {
    await ffmpeg(
      [...RAW, "-i", "pipe:0", "-c:a", "libvorbis", "-b:a", "48k", "-y", path],
      toS16(samples.map((v) => v * gain)),
    );
    const bytes = await ffmpeg(["-i", path, "-f", "f32le", "-ac", "1", "pipe:1"]);
    const x = new Float32Array(bytes.slice(0, bytes.length - bytes.length % 4).buffer);
    let max = 0, sum = 0;
    for (const v of x) {
      max = Math.max(max, Math.abs(v));
      sum += v * v;
    }
    seconds = x.length / RATE;
    peak = 20 * Math.log10(max);
    mean = 10 * Math.log10(sum / x.length);
    if (peak <= -1) break;
    gain *= 10 ** ((-1.5 - peak) / 20);
  }
  const size = (await Deno.stat(path)).size;
  total += size;
  const problems: string[] = [];
  if (seconds > maxSeconds || seconds < 0.5) problems.push(`length over ${maxSeconds}s`);
  if (!(peak <= -1)) problems.push("peak");
  if (!(mean > -30)) problems.push("too quiet");
  let words = "";
  if (say) {
    try {
      const heard = await transcribe(path, say.lang);
      const share = matched(say.line, heard, say.lang);
      const extra = normalise(heard, say.lang).length - normalise(say.line, say.lang).length;
      words = ` words=${Math.round(share * 100)}% extra=${Math.max(0, extra)}`;
      if (share < 0.7) problems.push(`words, heard: ${heard.trim()}`);
      if (extra > 2) problems.push(`spoke on: ${heard.trim()}`);
    } catch (e) {
      problems.push((e as Error).message);
    }
  }
  console.log(
    `${name}.ogg ${seconds.toFixed(2)}s peak=${peak.toFixed(1)}dB mean=${mean.toFixed(1)}dB ${size}B${words}` +
      (problems.length ? ` FAIL(${problems.join("; ")})` : " OK"),
  );
  if (problems.length) failures.push(name);
}

await Deno.mkdir(OUT, { recursive: true });
const keys = [Deno.env.get("GEMINI_API_KEY_2"), Deno.env.get("GEMINI_API_KEY")].filter((k): k is string => !!k);
if (!keys.length) throw new Error("missing TTS key");

// A clip that already passed and sits in the app is not asked for again (small daily quota).
const have = async (name: string) =>
  await Deno.stat(`zad_flutter/android/app/src/main/res/raw/${name}.ogg`).then(() => true, () => false);

// Which TTS model answered, and Google's words when it refuses.
let answered = "";
const logged: typeof fetch = async (input, init) => {
  const res = await fetch(input, init);
  const model = /models\/([^:]+):/.exec(String(input))?.[1] ?? "?";
  if (res.ok) answered = model;
  else {
    const body = (await res.clone().text()).replace(/\s+/g, " ").slice(0, 400);
    console.log(`TTS ${model} ${res.status} ${body}`);
    if (res.status === 400 && /speech_?metadata/i.test(body)) {
      console.log("STOP: speechMetadata refused");
      Deno.exit(2);
    }
  }
  return res;
};
let proven = false;

if (!await have("zad_alarm")) await save("zad_alarm", bars(0.45, 0.45, 0.72, 1, 1, 1, 1, 1), 11);

for (const moment of Object.keys(LINES) as Moment[]) {
  for (const lang of LANGS) {
    if (await have(`zad_voice_${moment}_${lang}`)) continue;
    const line = LINES[moment][lang];
    const statuses: number[] = [];
    const pcm = await synthesizeAlertPcm(
      line,
      keys,
      logged,
      { emotion: LINES[moment].emotion, country: COUNTRY[lang], voice: "female" },
      statuses,
    );
    if (!pcm) {
      console.log(`${moment}_${lang} FAIL(no audio, HTTP ${statuses.join(",")})`);
      failures.push(`${moment}_${lang}`);
      continue;
    }
    console.log(`${moment}_${lang} voiced by ${answered}`);
    const voice = await polish(pcm);
    const say = { line, lang };
    if (moment === "medicine") {
      await save(`zad_voice_medicine_${lang}`, voice, 6, say);
      await save(
        `zad_alarm_medicine_${lang}`,
        join(bars(0.45, 0.45, 0.72), voice, silence(0.15), bars(1, 1), silence(0.5)),
        15,
      );
    } else {
      await save(`zad_voice_${moment}_${lang}`, join(chime(), voice), 8, say);
    }
    // One good clip first: a bad request must not spend the quota on all of them.
    if (!proven && failures.length) {
      console.log("STOP: the first clip failed its check");
      Deno.exit(1);
    }
    proven = true;
    // The free TTS tier counts requests per minute.
    await new Promise((r) => setTimeout(r, 8_000));
  }
}

console.log(`total ${total} bytes`);
if (failures.length) {
  console.error(`FAILED: ${failures.join(", ")}`);
  Deno.exit(1);
}
