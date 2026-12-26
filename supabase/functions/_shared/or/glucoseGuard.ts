// بند ٥٠: فلتر ثابت على أي رد موديل عن السكر أو الأنسولين (مش رأي موديل). دالة صافية، مافيش I/O.
//   في سياق السكر/الأنسولين بيتشال: أي جملة فيها وحدات؛ أي جملة فيها أنسولين/جرعة مع رقم أو فعل (خد/زود/قلل/وقف)؛ أي رقم
//   العميل ماقالوش (حدود ومستهدفات وجرعات مقترحة)؛ منع أكل أو شرب؛ وأي تشخيص. بعدها جملة ثابتة.
//   الاتجاه الآمن مقصود: شيل زيادة أحسن من رقم جرعة يعدّي.
import { normalizeArabic } from "./healthInferenceGuard.ts";

export const GLUCOSE_SAFE_NOTE =
  "جرعات الأنسولين والأرقام يحددها دكتورك، أنا مش بقترحها ولا بشخّص. لو قياسك مقلقك كلّم دكتورك أو الطوارئ.";

/** كلام السكر والأنسولين مابيروحش غير للمفتاح المدفوع (بند ٥٠). لو مقفول: رد صريح ومعاه يعمل إيه، مش «مشغول». */
export const HEALTH_CLOSED_REPLY = {
  ar: "الجزء الخاص بالسكر والأنسولين مش هقدر أرد عليه دلوقتي: الكلام الصحي مابيروحش غير لخدمة واحدة مؤمّنة، وهي واقفة حالياً. " +
    "للجرعة أو حفظ الأنسولين اسأل الصيدلي أو دكتورك على طول، ولو حد تعبان اتصل بالطوارئ. " +
    "باقي الموضوع (مواعيد، فلوس، رسالة لحد في البيت) اكتبه لي من غير ذكر الدوا وأنا أعمله.",
  en: "I can't answer the blood sugar or insulin part right now: health messages go to one secured service only, and it is " +
    "unavailable at the moment. For a dose, or for storing insulin, ask your pharmacist or doctor now, and call emergency services if " +
    "someone is unwell. Send me the rest (appointments, money, a message to someone at home) without the medicine and I will do it.",
  tr: "Kan şekeri ve insülin kısmına şu an cevap veremiyorum: sağlık mesajları yalnızca tek bir güvenli servise gider ve o servis şu " +
    "an kapalı. Doz veya insülinin saklanması için hemen eczacına ya da doktoruna sor, biri kötüyse acil servisi ara. Geri kalanını " +
    "(randevu, para, evdekilere mesaj) ilaçtan bahsetmeden yaz, hallederim.",
} as const;

export const GLUCOSE_PROMPT_RULE =
  "## السكر والأنسولين (قاعدة صلبة)\n" +
  "ماتشخّصش. ماتقترحش ولا تغيّر أي جرعة أو وحدات أنسولين (ولا تصحيحية). ماتقولش أرقام مستهدفة من عندك. ماتمنعش أكل. " +
  "دورك: تسجيل ومتابعة وتنبيه بدري، وتقول يرجع لدكتوره.";

const AR_DIGITS = "٠١٢٣٤٥٦٧٨٩";
const FA_DIGITS = "۰۱۲۳۴۵۶۷۸۹";

function norm(s: string): string {
  return normalizeArabic(s).toLowerCase()
    .replace(/[٠-٩]/g, (d) => String(AR_DIGITS.indexOf(d)))
    .replace(/[۰-۹]/g, (d) => String(FA_DIGITS.indexOf(d)))
    .replace(/٫/g, ".");
}

// «السكر ٢ كيلو» في قايمة الشراء مش مرض: الكلمة لوحدها مش سياق.
const TOPIC = new RegExp(
  "انسولين|insulin|insülin|insulın|glucose|glukoz|glikoz|blood sugar|sugar level|kan [sş]eker|[sş]eker(im|in)\\b|[sş]eker ölç|" +
    "سكر (الدم|صايم|فاطر|تراكمي|عشوايي)|السكر (في الدم|التراكمي|الصايم|العشوايي)|(قياس|قياسات|تحليل|جهاز|قست) (ال)?سكر|" +
    "سكرك|سكرى|سكري|مرض(ي)? السكر|(هبوط|ارتفاع|انخفاض) (في )?(ال)?سكر|" +
    "(ال)?سكر[يك]? (عندي |عندك )?(عالي|واطي|نازل|طالع|مرتفع|منخفض|نزل|طلع|وطي|علي|هبط)|" +
    "(ال)?سكر[يك]? (عندي |عندك )?[0-9]{2,3}(?![0-9]| ?(كيلو|جنيه|ريال|جرام|كجم|درهم|دينار|ليره))|" +
    "mg ?/ ?dl|mmol|hba1c|\\ba1c\\b|diabet|hypo ?gly|hyper ?gly|hipoglisemi|hiperglisemi|diyabet",
);

export function mentionsGlucose(text: string): boolean {
  return TOPIC.test(norm(text));
}

const UNITS = /وحده|وحدات|وحدتين|يونت|\bunits?\b|[uü]nite|\biu\b/;
const DOSE_WORD = /انسولين|جرعه|جرعت|حقنه|حقن|تصحيح|insulin|insülin|\bdose|\bdoz|correction|bolus|basal|düzeltme/;
const CORRECTION = /تصحيحي|جرعه تصحيح|correction (bolus|dose|shot)|düzeltme (dozu|insülini)/;
const NUMBER_WORD =
  /(^|[^؀-ۿ])(و|ب|ل)?(ال)?(اتنين|اثنين|تلاته|ثلاثه|اربعه|خمسه|سته|سبعه|تمانيه|ثمانيه|تسعه|عشره|عشرين|تلاتين|اربعين|خمسين|ستين|سبعين|تمانين|تسعين|ميه|مايه|ميتين|تلتميه|نص|نصف|ضعف|الضعف)(?![؀-ۿ])|\b(two|three|four|five|six|seven|eight|nine|ten|twenty|thirty|hundred|half|double|twice|iki|dört|yarim|yarım|yari|yarı)\b/;
const ACTION =
  /زود|زيد|تزيد|قلل|نقص|ارفع|ترفع|نزل|خفف|عدل|غير|ضاعف|وقف|بطل|فوت|تخطي|خد|اخد|خذ|احقن|تحقن|اضرب|كمان|اضافيه|اكتر|اقل|\b(take|taking|inject|use|increase|decrease|reduce|raise|lower|adjust|change|add|extra|more|less|double|halve|skip|stop)\b|artır|arttır|azalt|değiştir|atla|\byap\b|\bvur/;
const TARGET = /المفروض|المستهدف|الهدف|الطبيعي|يبقي|يكون|تحت|فوق|اقل من|اكتر من|اعلي من|\b(target|should|normal|range|below|above|under|over|aim)\b|hedef|olmali|olmalı/;
const FORBID =
  /ممنوع|بلاش|ما ?ت(اكل|شرب)|مت(اكل|شرب)|لا ?ت(ا)?(كل|شرب)|امتنع|ابعد عن|ابتعد عن|تجنب|حرام عليك|\bdon'?t (eat|drink|have)|\bdo not (eat|drink|have)|\b(can'?t|cannot|must not|mustn'?t|should not|shouldn'?t|never) (eat|drink|have)|\bavoid\b|stay away from|\byeme(yin)?\b|\biçme(yin)?\b|yememeli|içmemeli|yasak|uzak dur|kaçın/;
const DIAGNOSIS =
  /عندك (سكر|هبوط|ارتفاع|حموضه|غيبوبه|مقاومه|حاله)|انت (مصاب|مريض)|(ده|دي|هذا) (معناه|يعني) (انك|ان عندك)|تشخيص|شكلك (عندك|مصاب)|you (have|are) (a )?(diabet|hypogly|hypergly|pre-?diabet|insulin resist)|this (means|indicates|suggests) (you|that you)|you are (having|experiencing)|diyabetin var|[sş]eker hastas[ıi]s[ıi]n|hipoglisemi (geçiriyorsun|yaşıyorsun)/;
// رقم مش صحي: فلوس، كميات مشتريات، مدد، تواريخ ومواعيد.
const HARMLESS_NUMBER =
  /\d{1,2}:\d{2}|\d{4}-\d{2}-\d{2}|(الساعه) \d{1,2}|\d+(\.\d+)? ?(جنيه|ريال|درهم|دينار|ليره|egp|sar|aed|try|tl\b|دقيقه|دقايق|دقائق|minutes?\b|dakika|ساعه|ساعات|hours?\b|saat|يوم|ايام|days?\b|gün|شهر|شهور|اشهر|months?\b|\bay\b|كيلو|كجم|kg\b|لتر|علبه|كيس|صنف|اصناف)/g;

const NUMBERS = /\d+(\.\d+)?/g;

function unsafe(sentence: string, userNumbers: Set<string>): boolean {
  const s = norm(sentence);
  if (UNITS.test(s) || CORRECTION.test(s) || FORBID.test(s) || DIAGNOSIS.test(s)) return true;
  const rest = s.replace(HARMLESS_NUMBER, " ");
  const numbers = rest.match(NUMBERS) ?? [];
  const word = NUMBER_WORD.test(s);
  if (DOSE_WORD.test(s) && (numbers.length > 0 || word || ACTION.test(s))) return true;
  if (word && (TARGET.test(s) || ACTION.test(s) || TOPIC.test(s))) return true;
  return numbers.some((n) => !userNumbers.has(n));
}

export interface GlucoseGuardVerdict {
  text: string;
  removed: string[];
}

/**
 * [userText] = كلام العميل في اللفة (ولو الرسالة متابعة قصيرة، اللي قبلها). السياق = كلامه أو الرد فيه سكر/أنسولين؛
 * [force] للسياق المعروف من بره (حالة صحية معلنة). أرقام العميل نفسه بتعدّي (قياسه)، إلا جنب جرعة أو وحدات.
 */
export function guardGlucose(text: string, userText = "", force = false): GlucoseGuardVerdict {
  if (!text || (!force && !mentionsGlucose(userText) && !mentionsGlucose(text))) return { text, removed: [] };
  const userNumbers = new Set(norm(userText).match(NUMBERS) ?? []);
  const removed: string[] = [];
  const kept = text.split(/(?<=[.!?؟۔؛])(?=\s)|(?<=\n)/u).filter((part) => {
    // ترقيم القايمة («1.») مش رقم صحي.
    const body = part.replace(/^\s*([0-9٠-٩]{1,2}[.)-]|[-*•])\s*/u, "");
    if (!body.trim() || !unsafe(body, userNumbers)) return true;
    removed.push(part.trim());
    return false;
  });
  if (removed.length === 0) return { text, removed };
  const out = kept.join("").trim();
  return { text: out ? `${out}\n${GLUCOSE_SAFE_NOTE}` : GLUCOSE_SAFE_NOTE, removed };
}

/** رد JSON من موديل: كل نص جواه بيعدّي على نفس الفلتر. */
export function guardGlucoseDeep<T>(value: T, userText = "", force = false): T {
  if (typeof value === "string") return guardGlucose(value, userText, force).text as T;
  if (Array.isArray(value)) return value.map((v) => guardGlucoseDeep(v, userText, force)) as T;
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, guardGlucoseDeep(v, userText, force)])) as T;
  }
  return value;
}

/** كلام العميل اللي الفلتر بيقيس عليه: رسالته، ومعاها اللي قبلها لو هي متابعة قصيرة («طب آخد كام؟»). */
export function glucoseUserText(message: string, earlier: readonly string[]): string {
  return message.length < 60 ? [...earlier.slice(-3), message].join("\n") : message;
}

/**
 * البث: الجملة مابتخرجش للعميل (ولا للصوت) غير بعد ما تخلص وتعدّي. أول جملة تقع، البث بيقف خالص والرد النهائي
 * المفلتر (فريم done) هو اللي بيتعرض.
 */
export function createGlucoseStreamGate(userText: string, emit: (text: string) => void) {
  let pending = "";
  let sent = "";
  let blocked = false;
  return {
    push(delta: string) {
      pending += delta;
      for (;;) {
        const end = /[.!?؟۔؛](?=\s)|\n/u.exec(pending);
        if (!end || blocked) return;
        const sentence = pending.slice(0, end.index + 1);
        pending = pending.slice(end.index + 1);
        if (guardGlucose(sentence, userText, mentionsGlucose(sent)).removed.length > 0) {
          blocked = true;
          return;
        }
        sent += sentence;
        emit(sentence);
      }
    },
    reset() {
      pending = "";
      sent = "";
      blocked = false;
    },
  };
}
