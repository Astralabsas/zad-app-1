// الوقت من كلام العميل نفسه، مش من تخمين الموديل: «صحيني 2» الساعة ٢ الجاية على ساعة ١٢، مش «بعد ساعتين».
// دالة صافية. null = العميل ماقالش وقت واضح (أو قال وقتين، أو سمّى يوم) فوقت الموديل يفضل.

export interface LocalNow { date: string; time: string; utc_offset: string }
export interface SaidTime { iso: string; relative: boolean }

export const plain = (text: string): string =>
  String(text ?? "")
    .replace(/[\u064B-\u065F\u0670]/g, "")
    .replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d)))
    .replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").replace(/چ/g, "ج")
    .toLowerCase()
    .replace(/[^\p{L}\p{N}:/]+/gu, " ")
    .trim();

/** يوم متسمّي أو «قبلها»: الوقت لوحده مايكفيش. */
const DAY_OR_OFFSET =
  /(^| )[وفلب]?(بكره|بكرا|باجر|باكر|غدا|النهارده|اليوم|الليله|امبارح|السبت|الحد|الاحد|الاتنين|الاثنين|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه|الاسبوع|الشهر|يوم|يناير|فبراير|مارس|ابريل|مايو|يونيو|يوليو|اغسطس|سبتمبر|اكتوبر|نوفمبر|ديسمبر|قبل|قبلها|tomorrow|today|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday)( |$)|\d\/\d/;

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

/** الساعة الواحدة الواضحة في الكلام. null = مفيش، أو أكتر من رقم. */
function oneClock(rest: string): { hour: number; minute: number; extra: number; part: string } | null {
  const clocks = [...rest.matchAll(CLOCK)].filter((m) =>
    m[1] || m[3] || m[5] || (FILLER.test(rest.slice(0, m.index)) && m.index! + m[0].length === rest.length)
  );
  if (clocks.length !== 1) return null;
  const m = clocks[0];
  if (/\d/.test(rest.slice(0, m.index) + rest.slice(m.index! + m[0].length))) return null;
  const hour = Number(m[2]), minute = Number(m[3] ?? 0);
  if (hour > 23 || minute > 59) return null;
  return { hour, minute, extra: EXTRA[m[4]] ?? 0, part: m[5] ?? "" };
}

// أيام الأسبوع (0 = الأحد). «الاتنين» = الاتنين الاتنين و«الحد» = الليمت: يوم بس بعد «يوم» أو قبل «الساعة/الجاي».
const AR = (names: string) => `[وف]?(?:[بل]?ال|لل)(?:${names})`;
const TRAP = (names: string) => `(?:[وف]?[بل]?يوم ${AR(names)}|${AR(names)}(?= (?:الساعه|ساعه|الجاي|الجايه)(?: |$)))`;
const word = (pattern: string) => new RegExp(`(?<=^| )(?:${pattern})(?= |$)`);
const WEEKDAYS = [
  `${AR("احد")}|${TRAP("حد")}|sunday|pazar`,
  `${TRAP("اتنين|اثنين")}|monday|pazartesi`,
  `${AR("تلات|تلاتا|ثلاثاء|ثلاثا")}|tuesday|sal[ıi]`,
  `${AR("اربع|اربعاء|اربعا")}|wednesday|çarşamba`,
  `${AR("خميس")}|thursday|perşembe`,
  `${AR("جمعه")}|friday|cuma`,
  `${AR("سبت")}|saturday|cumartesi`,
].map(word);
const AFTER_TOMORROW = /(?<=^| )(?:[وف]?بعد (?:بكره|بكرا|باجر|باكر|غدا)|(?:the )?day after tomorrow)(?= |$)/g;
/** «على غدا» أكلة مش يوم. */
const TOMORROW = word("(?<!(?<![^ ])(?:علي|ع|عزومه) )[وفل]?(?:بكره|بكرا|باجر|باكر|غدا)|tomorrow|yar[ıi]n");
const TODAY = word("[وف]?(?:النهارده|اليوم|الليله|امبارح)|today|tonight|yesterday|bugün");
/** أسبوع تاني، تكرار، تاريخ بالرقم، أو «قبل/بعد يوم»: اليوم لوحده مايحددش التاريخ. */
const UNSURE = new RegExp(
  "اسبوع|شهر|week|month|hafta|اللي (?:بعد|فات)|بعد (?:الجاي|القادم)|(?:^| )[وف]?كل(?: |$)|(?:^| )(?:every|weekly|daily)(?: |$)|" +
    "(?:^| )her (?:g[uü]n|pazar|sal|çarşamba|perşembe|cuma)|يومين|\\d (?:ايام|يوم|days)|(?:قبل|قبلها) ب?يوم|" +
    "(?:^| )(?:قبل|بعد|before|after) (?:يوم )?(?:ال(?:سبت|حد|احد|اتنين|اثنين|تلات|ثلاثاء|اربع|خميس|جمعه)|\\w+day(?: |$))|" +
    "\\d/\\d|(?:يوم|تاريخ|يناير|فبراير|مارس|ابريل|مايو|يونيو|يوليو|اغسطس|سبتمبر|اكتوبر|نوفمبر|ديسمبر) \\d|" +
    "\\d (?:يناير|فبراير|مارس|ابريل|مايو|يونيو|يوليو|اغسطس|سبتمبر|اكتوبر|نوفمبر|ديسمبر|january|february|march|april|may|june|july|august|" +
    "september|october|november|december|ocak|şubat|mart|nisan|mayıs|haziran|temmuz|ağustos|eylül|ekim|kasım|aralık)|" +
    "(?:january|february|march|april|june|july|august|september|october|november|december) \\d|\\d(?:st|nd|rd|th)(?: |$)|" +
    // «بكره الجمعه ١١»: the day is already «بكره», so the number is the clock, not the date «الجمعه ١١».
    "(?<!(?:بكره|بكرا|باجر|باكر|غدا) )(?:الاتنين|الاثنين|الحد|الاحد|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه|السبت|day) \\d",
);

const offsetMs = (utc: string): number => {
  const [h, m] = utc.slice(1).split(":").map(Number);
  return (utc.startsWith("-") ? -1 : 1) * ((h || 0) * 60 + (m || 0)) * 60_000;
};

const TOMORROW_TRAP_DAY = /(?:^| )(?:[وف]?بعد )?[وفل]?(?:بكره|بكرا|باجر|باكر|غدا) [وف]?ال(اتنين|اثنين|حد)(?= |$)/;

function namedDay(text: string, nowDate?: string): { days: number[]; tomorrow: boolean; later: number; rest: string } | null {
  if (UNSURE.test(text) || [...text.matchAll(RELATIVE)].length) return null;
  const later = text.match(AFTER_TOMORROW)?.length ?? 0;
  const rest = text.replace(AFTER_TOMORROW, " ").replace(/ +/g, " ").trim();
  const days = WEEKDAYS.flatMap((re, day) => re.test(rest) ? [day] : []);
  const trap = TOMORROW_TRAP_DAY.exec(text);
  if (trap) {
    const d = trap[1] === "حد" ? 0 : 1;
    if (!days.includes(d)) days.push(d);
  }
  const tomorrow = TOMORROW.test(rest);
  if (TODAY.test(rest)) return null;
  if (days.length === 1 && Number(tomorrow) + later === 1 && nowDate) {
    const todayMs = Date.parse(`${nowDate}T00:00:00Z`);
    if (!Number.isNaN(todayMs) && (new Date(todayMs).getUTCDay() + (tomorrow ? 1 : 2)) % 7 === days[0]) {
      return { days: [], tomorrow, later, rest };
    }
    return null;
  }
  if (days.length + Number(tomorrow) + later !== 1) return null;
  return { days, tomorrow, later, rest };
}

/** The weekdays (0 = Sunday) the customer named. */
export function saidWeekdays(words: string): number[] {
  const text = plain(words);
  return WEEKDAYS.flatMap((re, day) => re.test(text) ? [day] : []);
}

const RANGE = new RegExp(
  "(?<=^| )من (?:الساعه )?(\\d{1,2})(?::(\\d{2}))?( ونص| وربع| وتلت)?(?: ?" + PART + ")? (?:ل ?|لحد |حتي |الي )(?:الساعه )?" +
    "(\\d{1,2})(?::\\d{2})?(?: ونص| وربع| وتلت| الا ربع| الا تلت)?(?: ?" + PART + ")?(?= |$)",
);
/** Work and study happen in the daytime; a night shift does not, so «شيفت» is not here. */
const DAYTIME = /(^| )(ال)?(امتحان|اختبار|مقابله|انترفيو|اجتماع|ميتنج|محاضره|سكشن|درس|كورس|تدريب|شغل|ورشه|ندوه)( |$)/;

/**
 * The start of an appointment stated from nothing: one named day ahead and one clock or «من X لـ Y».
 * null = not certain enough to write without the model.
 */
export function statedStart(words: string, now: LocalNow): string | null {
  const day = namedDay(plain(words).replace(/ـ/g, "").replace(/بعد (الضهر|الظهر)/g, "العصر"), now.date);
  if (!day) return null;
  const range = day.rest.match(RANGE);
  const rest = range ? day.rest.replace(RANGE, " ") : day.rest;
  if (/(^| )(قبل|بعد|لحد|حتي) (الساعه )?\d/.test(rest) || (range && /\d/.test(rest))) return null;
  const clock = range
    ? { hour: Number(range[1]), minute: Number(range[2] ?? 0), extra: EXTRA[range[3]] ?? 0, part: range[4] ?? "" }
    : oneClock(rest);
  if (!clock || clock.hour > 23 || clock.minute > 59) return null;
  let { hour } = clock;
  const endPart = range?.[6];
  if (clock.part) hour = hour24(hour, clock.part);
  else if (hour >= 1 && hour <= 12) {
    if (endPart) {
      const end = hour24(Number(range![5]), endPart);
      hour = hour % 12 + 12 < end ? hour % 12 + 12 : hour % 12;
    } else if (!DAYTIME.test(day.rest)) return null;
    else if (hour <= 6) hour += 12;
  }
  const local = Date.parse(`${now.date}T${now.time}:00Z`);
  const today = Date.parse(`${now.date}T00:00:00Z`);
  const ahead = day.days.length ? (day.days[0] - new Date(today).getUTCDay() + 7) % 7 : day.tomorrow ? 1 : 2;
  let wall = today + ahead * 86_400_000 + (hour * 60 + clock.minute + clock.extra) * 60_000;
  if (wall <= local) wall += 7 * 86_400_000;
  return new Date(wall - offsetMs(now.utc_offset || "+00:00")).toISOString();
}

/**
 * يوم واحد متسمّي (يوم أسبوع، بكره، بعد بكره) والموديل حط تاريخ تاني ⇒ التاريخ الصح بساعة العميل
 * (أو ساعة الموديل). null = وقت الموديل يفضل. [existing] في التعديل: لو اليوم المتسمّي هو يوم الميعاد الحالي
 * فالعميل بيشاور عليه، مش بينقل ليه.
 */
function saidDay(model: string, words: string, now: LocalNow, existing?: string): string | null {
  const said = namedDay(plain(words), now.date);
  if (!said) return null;
  const { days, tomorrow, rest } = said;
  const offset = offsetMs(now.utc_offset || "+00:00");
  const local = Date.parse(`${now.date}T${now.time}:00Z`);
  const wall = Date.parse(model) + offset;
  if (Number.isNaN(wall)) return null;
  const date = (t: number) => Math.floor(t / 86_400_000);
  const weekday = (t: number) => new Date(t).getUTCDay();
  const today = date(local);
  let target: number;
  if (days.length) {
    if (weekday(wall) === days[0]) return null;
    if (existing && weekday(Date.parse(existing) + offset) === days[0]) return null;
    target = today + (days[0] - weekday(local) + 7) % 7;
  } else {
    target = today + (tomorrow ? 1 : 2);
    if (date(wall) === target) return null;
  }

  let time = wall - date(wall) * 86_400_000;
  const clock = oneClock(rest);
  if (clock) {
    const { hour, minute, extra, part } = clock;
    // من غير صبح ولا ليل: النص اللي أقرب لساعة الموديل.
    const hours = part ? [hour24(hour, part)] : hour > 12 || hour === 0 ? [hour] : [hour % 12, hour % 12 + 12];
    const at = (h: number) => (h * 60 + minute + extra) * 60_000;
    time = hours.map(at).sort((a, b) => Math.abs(a - time) - Math.abs(b - time))[0];
  }
  let moved = target * 86_400_000 + time;
  if (days.length && moved <= local) moved += 7 * 86_400_000;
  return new Date(moved - offset).toISOString();
}

export function saidTime(words: string, now: LocalNow): SaidTime | null {
  const text = plain(words);
  if (DAY_OR_OFFSET.test(text) || TOMORROW.test(text) || WEEKDAYS.some((day) => day.test(text))) return null;
  const offset = offsetMs(now.utc_offset);
  // «ساعة الحيطة»: حقول UTC فيها توقيت العميل.
  const local = Date.parse(`${now.date}T${now.time}:00Z`);
  const iso = (wall: number) => new Date(wall - offset).toISOString();

  const relative = [...text.matchAll(RELATIVE)];
  const rest = text.replace(RELATIVE, " ").replace(/ +/g, " ").trim();
  if (relative.length) {
    if (relative.length > 1 || /\d/.test(rest)) return null;
    return { iso: iso(local + relativeMinutes(relative[0]) * 60_000), relative: true };
  }

  const clock = oneClock(rest);
  if (!clock) return null;
  const { hour, minute, extra, part } = clock;
  // «كل يوم ٧» من غير صبح ولا ليل: التكرار مش مكانه التخمين.
  if (!part && /(^| )كل /.test(text)) return null;

  const exact = hour > 12 || hour === 0 || part !== "";
  const hours = part ? [hour24(hour, part)] : exact ? [hour] : [hour % 12, hour % 12 + 12];
  const day = Date.parse(`${now.date}T00:00:00Z`);
  const next = [0, 1, 2]
    .flatMap((d) => hours.map((h) => day + d * 86_400_000 + (h * 60 + minute + extra) * 60_000))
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
  if (!said) return saidDay(model, words, now, existing) ?? model;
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
