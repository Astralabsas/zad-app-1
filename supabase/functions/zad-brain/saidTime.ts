// الوقت من كلام العميل نفسه، مش من تخمين الموديل: «صحيني 2» الساعة ٢ الجاية على ساعة ١٢، مش «بعد ساعتين».
// دالة صافية. null = العميل ماقالش وقت واضح (أو قال وقتين، أو سمّى يوم) فوقت الموديل يفضل.

export interface LocalNow { date: string; time: string; utc_offset: string }
export interface SaidTime { iso: string; relative: boolean }

const plain = (text: string): string =>
  String(text ?? "")
    .replace(/[\u064B-\u065F\u0670]/g, "")
    .replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d)))
    .replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه")
    .toLowerCase()
    .replace(/[^\p{L}\p{N}:/]+/gu, " ")
    .trim();

/** يوم متسمّي أو «قبلها»: الوقت لوحده مايكفيش. */
const DAY_OR_OFFSET =
  /(^| )[وفلب]?(بكره|بكرا|غدا|النهارده|اليوم|الليله|امبارح|السبت|الحد|الاحد|الاتنين|الاثنين|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه|الاسبوع|الشهر|يوم|يناير|فبراير|مارس|ابريل|مايو|يونيو|يوليو|اغسطس|سبتمبر|اكتوبر|نوفمبر|ديسمبر|قبل|قبلها|tomorrow|today|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday)( |$)|\d\/\d/;

const RELATIVE =
  /(?:(?:بعد|كمان) (?:(\d{1,3}) ?(دقيقه|دقايق|دقائق|د|ساعه|ساعات)|(دقيقه|دقيقتين|ساعه|ساعتين|نص ساعه|ربع ساعه|تلت ساعه)( ونص| وربع| وتلت)?)|(?<=^| )(نص ساعه|ربع ساعه))(?= |$)/g;

const PART = "(الفجر|الصبح|صباحا|الصباح|الضهر|الظهر|ضهرا|ظهرا|العصر|المغرب|العشا|العشاء|مساءا|مساء|المسا|بالليل|بليل|ليلا|am|pm|ص|م)";
const CLOCK = new RegExp(
  "(?<=^| )(?:(الساعه |ساعه |صحيني |صحينى |المنبه علي |منبه علي ))?(\\d{1,2})(?::(\\d{2}))?" +
    "( ونص| وربع| وتلت| الا ربع| الا تلت)?(?: ?" + PART + ")?(?= |$)",
  "g",
);
/** رسالة هي الرقم نفسه: «بقولك 2»، «لا 8». */
const FILLER = /^(?:(?:بقولك|قولتلك|قلتلك|لا|لاء|خليه|خليها|علي|ع|يا|اه|ايوه|تمام|اقصد|قصدي|طب|بس) )*$/;

const EXTRA: Record<string, number> = { " ونص": 30, " وربع": 15, " وتلت": 20, " الا ربع": -15, " الا تلت": -20 };

function hour24(h: number, part: string): number {
  const am = h % 12, pm = am + 12;
  if (/^(الفجر|الصبح|صباحا|الصباح|am|ص)$/.test(part)) return am;
  if (/^(الضهر|الظهر|ضهرا|ظهرا)$/.test(part)) return h === 11 ? 11 : pm;
  if (/^(بالليل|بليل|ليلا)$/.test(part)) return am <= 4 ? am : pm;
  return pm;
}

function relativeMinutes(m: RegExpMatchArray): number {
  if (m[1]) return Number(m[1]) * (m[2].startsWith("س") ? 60 : 1);
  const word = m[3] ?? m[5];
  const unit = { "دقيقه": 1, "دقيقتين": 2, "ساعه": 60, "ساعتين": 120, "نص ساعه": 30, "ربع ساعه": 15, "تلت ساعه": 20 }[word]!;
  return unit + (m[4] ? EXTRA[m[4]] : 0);
}

export function saidTime(words: string, now: LocalNow): SaidTime | null {
  const text = plain(words);
  if (DAY_OR_OFFSET.test(text)) return null;
  const sign = now.utc_offset.startsWith("-") ? -1 : 1;
  const [oh, om] = now.utc_offset.slice(1).split(":").map(Number);
  const offset = sign * ((oh || 0) * 60 + (om || 0)) * 60_000;
  // «ساعة الحيطة»: حقول UTC فيها توقيت العميل.
  const local = Date.parse(`${now.date}T${now.time}:00Z`);
  const iso = (wall: number) => new Date(wall - offset).toISOString();

  const relative = [...text.matchAll(RELATIVE)];
  const rest = text.replace(RELATIVE, " ").replace(/ +/g, " ").trim();
  if (relative.length) {
    if (relative.length > 1 || /\d/.test(rest)) return null;
    return { iso: iso(local + relativeMinutes(relative[0]) * 60_000), relative: true };
  }

  const clocks = [...rest.matchAll(CLOCK)].filter((m) =>
    m[1] || m[3] || m[5] || (FILLER.test(rest.slice(0, m.index)) && m.index! + m[0].length === rest.length)
  );
  if (clocks.length !== 1) return null;
  const m = clocks[0];
  if (/\d/.test(rest.slice(0, m.index) + rest.slice(m.index! + m[0].length))) return null;
  const hour = Number(m[2]), minute = Number(m[3] ?? 0), part = m[5] ?? "";
  if (hour > 23 || minute > 59) return null;
  // «كل يوم ٧» من غير صبح ولا ليل: التكرار مش مكانه التخمين.
  if (!part && /(^| )كل /.test(text)) return null;

  const exact = hour > 12 || hour === 0 || part !== "";
  const hours = part ? [hour24(hour, part)] : exact ? [hour] : [hour % 12, hour % 12 + 12];
  const day = Date.parse(`${now.date}T00:00:00Z`);
  const next = [0, 1, 2]
    .flatMap((d) => hours.map((h) => day + d * 86_400_000 + (h * 60 + minute + (EXTRA[m[4]] ?? 0)) * 60_000))
    .filter((t) => t > local)
    .sort((a, b) => a - b)[0];
  return { iso: iso(next), relative: false };
}

/**
 * وقت الميعاد بعد مراجعته على كلام العميل. [existing] = وقت الميعاد الحالي في التعديل: ساعة من غير يوم
 * ماتنقلش ميعاد جاي في يوم تاني للنهارده. ووقت الموديل الأبعد من ٣٦ ساعة يوم اتقال قبل كده، فبيفضل.
 */
export function correctedStart(model: string, words: string | undefined, now: LocalNow | undefined, existing?: string): string {
  if (!words || !now?.date || !now.time) return model;
  const said = saidTime(words, now);
  if (!said) return model;
  if (said.relative) return said.iso;
  const offset = now.utc_offset || "+00:00";
  const nowMs = Date.parse(`${now.date}T${now.time}:00${offset}`);
  if (Date.parse(model) - nowMs > 36 * 3_600_000) return model;
  if (existing) {
    const localDay = (t: string) => new Date(Date.parse(t) + Date.parse("1970-01-01T00:00:00Z") - Date.parse(`1970-01-01T00:00:00${offset}`)).toISOString().slice(0, 10);
    if (Date.parse(existing) > nowMs && localDay(existing) > now.date && localDay(existing) !== localDay(said.iso)) return model;
  }
  return said.iso;
}

const WAKE_WORDS = /صحي(ني|نا)|[اهح]صحي( |$)|منبه|(^| )[وب]?(يرن|ترن|رن|رنه|جرس)( |$)|صحيان/;

/** العميل طلب يتصحّى أو منبه: في رسالته دي، أو (لو رسالته متابعة قصيرة) في اللي قبلها. */
export function asksToRing(said: string | undefined, heard: string | undefined): boolean {
  const text = plain(said ?? "");
  if (WAKE_WORDS.test(text)) return true;
  if (!text || text.split(" ").length > 6) return false;
  const earlier = String(heard ?? "").split("\n").slice(-4, -1).map(plain);
  return earlier.some((line) => WAKE_WORDS.test(line));
}
