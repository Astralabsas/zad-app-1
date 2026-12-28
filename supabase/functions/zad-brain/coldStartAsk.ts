// E28-2: سؤال البداية بيكتبه السيرفر مش الموديل، عشان «سؤالين بالكتير» تتعد بالظبط.
// الصف (user_id, key) بيتسجل الأول؛ لو التسجيل فشل (أو اتسأل قبل كده) السؤال مابيتبعتش.

import type { DialectCode } from "../_shared/dialect.ts";

export const COLD_START_KEYS = ["income_source", "pay_day"] as const;
export type ColdStartKey = typeof COLD_START_KEYS[number];

/** للبرومبتات كلها (جيميناي وGroq والتحليل اليومي). */
export const NEVER_ASK_PAY_RULE =
  "ماتسألش أبداً عن مصدر الدخل ولا يوم القبض؛ لو قالهم سجّلهم بـupdate_customer_profile.";

/** نص ثابت لكل لهجة (DialectCode)، بصيغة تنفع للراجل والست قد ما اللهجة تسمح. */
export const COLD_START_QUESTIONS: Record<DialectCode, Record<ColdStartKey, string>> = {
  EG: {
    income_source: "سؤال صغير: مصدر دخلك الأساسي إيه؟ مرتب، شغل حر، ولا حاجة تانية؟",
    pay_day: "سؤال صغير: يوم القبض في الشهر إمتى؟ عشان أحسب الشهر صح.",
  },
  SA: {
    income_source: "سؤال سريع: وش مصدر دخلك الأساسي؟ راتب، عمل حر، ولا شي ثاني؟",
    pay_day: "سؤال سريع: متى ينزل الراتب بالشهر؟ عشان أحسب الشهر صح.",
  },
  GULF: {
    income_source: "سؤال سريع: شنو مصدر دخلك الأساسي؟ راتب، شغل حر، ولا شي ثاني؟",
    pay_day: "سؤال سريع: متى ينزل الراتب بالشهر؟ عشان أحسب الشهر صح.",
  },
  LEVANT: {
    income_source: "سؤال زغير: شو مصدر دخلك الأساسي؟ معاش، شغل حر، ولا شي تاني؟",
    pay_day: "سؤال زغير: أيمتى بينزل المعاش بالشهر؟ مشان أحسب الشهر صح.",
  },
  IQ: {
    income_source: "سؤال صغير: شنو مصدر دخلك الأساسي؟ راتب، شغل حر، لو شي ثاني؟",
    pay_day: "سؤال صغير: شوكت ينزل الراتب بالشهر؟ حتى أحسب الشهر صح.",
  },
  MA: {
    income_source: "سؤال صغير: شنو هو المصدر الأساسي ديال المدخول؟ صالير، خدمة حرة، ولا شي حاجة أخرى؟",
    pay_day: "سؤال صغير: إمتى كيدخل الصالير فالشهر؟ باش نحسب الشهر مزيان.",
  },
  TN: {
    income_source: "سؤال صغير: شنوة المصدر الأساسي للمدخول؟ شهرية، خدمة حرة، ولا حاجة أخرى؟",
    pay_day: "سؤال صغير: وقتاش تدخل الشهرية؟ باش نحسب الشهر مليح.",
  },
  DZ: {
    income_source: "سؤال صغير: واش هو المصدر الأساسي تاع المدخول؟ شهرية، خدمة حرة، ولا حاجة وحدوخرة؟",
    pay_day: "سؤال صغير: وقتاش تدخل الشهرية؟ باش نحسب الشهر مليح.",
  },
  LY: {
    income_source: "سؤال صغير: شني المصدر الأساسي للدخل؟ مرتب، شغل حر، ولا حاجة تانية؟",
    pay_day: "سؤال صغير: امتى ينزل المرتب في الشهر؟ باش نحسب الشهر صح.",
  },
  SD: {
    income_source: "سؤال صغير: مصدر دخلك الأساسي شنو؟ مرتب، شغل حر، ولا حاجة تانية؟",
    pay_day: "سؤال صغير: المرتب بينزل متين في الشهر؟ عشان أحسب الشهر صاح.",
  },
  YE: {
    income_source: "سؤال صغير: أيش مصدر دخلك الأساسي؟ راتب، شغل حر، ولا شي ثاني؟",
    pay_day: "سؤال صغير: متى ينزل الراتب في الشهر؟ علشان أحسب الشهر صح.",
  },
  TR: {
    income_source: "Küçük bir soru: Ana gelir kaynağın ne? Maaş mı, serbest iş mi, başka bir şey mi?",
    pay_day: "Küçük bir soru: Maaşın ayın kaçında yatıyor? Ayı doğru hesaplayayım.",
  },
  EN: {
    income_source: "Quick one: what's your main source of income? Salary, freelance, or something else?",
    pay_day: "Quick one: which day of the month do you get paid? That way I'll count your month right.",
  },
};

/** رد زاد السابق كان فيه سؤال من دول ⇒ أداة الملف لازم تتعرض (الجواب ممكن يبقى «٢٥» وبس). */
export function askedColdStartIn(text: string): boolean {
  return Object.values(COLD_START_QUESTIONS).some((q) => COLD_START_KEYS.some((k) => text.includes(q[k])));
}

// deno-lint-ignore no-explicit-any
type Sb = { from(table: string): any };

/** null = القراية فشلت: ماتسألش. */
export async function loadColdStartAsked(sb: Sb, userId: string): Promise<string[] | null> {
  try {
    const { data, error } = await sb.from("zad_cold_start_asks").select("key").eq("user_id", userId);
    return error ? null : ((data ?? []) as Array<{ key: string }>).map((r) => r.key);
  } catch {
    return null;
  }
}

/** insert واحد ذرّي: true = الصف اتكتب دلوقتي، والسؤال يتبعت. أي خطأ (ومنه «اتسأل قبل كده») = false. */
export async function claimColdStartAsk(sb: Sb, userId: string, key: ColdStartKey, channel: "chat" | "moment"): Promise<boolean> {
  try {
    const { error } = await sb.from("zad_cold_start_asks").insert({ user_id: userId, key, channel });
    if (error && error.code !== "23505") console.error("[cold_start] claim failed:", error.message);
    return !error;
  } catch (e) {
    console.error("[cold_start] claim threw:", e);
    return false;
  }
}

/** السؤال ماطلعش من أي قناة ⇒ مايتحسبش. */
export async function releaseColdStartAsk(sb: Sb, userId: string, key: ColdStartKey): Promise<void> {
  const { error } = await sb.from("zad_cold_start_asks").delete().eq("user_id", userId).eq("key", key);
  if (error) console.error("[cold_start] release failed:", error.message);
}

/** مبالغة في المنع مقصودة: السؤال بيستنى لفة تانية، مابيضيعش. */
const EMERGENCY =
  /طوار[ئي]|اسعاف|مستشف[ىي]|حادث|حريق|ولعت|الحقني|الحقوني|نجد[ةه]|مغم[ىي]|اغم[ىي]|نزيف|بينزف|بيختنق|اختناق|تسمم|غاز|\b(?:emergency|ambulance|hospital|accident|fire|bleeding|unconscious|help me)\b|\bacil\b|ambulans|hastane|yangın|\bkaza\b/i;

/** «إبر الأنسولين لازم قبل الغدا وماينفعش تتأجل»: somebody with a thing to solve now is not asked about their salary. */
const PRESSING = /انسولين|علاج|(?<!\p{L})(?:ال|ب|و)?دوا|دكتور|لازم|ضروري|مستعجل|ينفعش|يتاجل|تتاجل|ينتهي|عطل|مقطوع|(?<!\p{L})(?:urgent|insulin|medicine)/iu;

export interface ColdStartTurn {
  /** snap.cold_start.ask */
  ask: readonly string[];
  message: string;
  reply: string;
  voice: boolean;
  /** كروت تأكيد في الرد. */
  proposals: number;
  /** الرسالة مش كلام العميل المباشر (إشعار، محوّلة، إعادة، تحليل، فحص). */
  synthetic: boolean;
  support: boolean;
  child: boolean;
  /** ظرف/تعافي، أزمة فلوس، وضع «مفلس»، أو رد حارس أمان. */
  crisis: boolean;
  tools: readonly string[];
}

/** المفتاح اللي يتسأل في آخر الرد ده، أو null. */
export function coldStartKeyFor(t: ColdStartTurn): ColdStartKey | null {
  const key = COLD_START_KEYS.find((k) => t.ask.includes(k));
  if (!key) return null;
  if (t.voice || t.proposals > 0 || t.synthetic || t.support || t.child || t.crisis) return null;
  if (t.tools.some((n) => n === "emergency_card" || n === "set_life_circumstance" || n === "open_support_ticket")) return null;
  const text = `${t.message}\n${t.reply}`.replace(/[أإآ]/g, "ا");
  if (EMERGENCY.test(text)) return null;
  if (PRESSING.test(t.message.replace(/[أإآ]/g, "ا"))) return null;
  // الرد أصلاً بيسأل حاجة ⇒ سؤالين ورا بعض، وجواب «٢٥» مايبقاش معروف لأنهي واحد.
  if (!t.reply.trim() || /[?؟]/.test(t.reply)) return null;
  return key;
}

/** الرد زي ما هيتبعت: بالسؤال لو مسموح واتسجل، وإلا من غير أي تغيير. */
export async function withColdStartQuestion(sb: Sb, userId: string, dialect: DialectCode, turn: ColdStartTurn): Promise<string> {
  const key = coldStartKeyFor(turn);
  if (!key || !(await claimColdStartAsk(sb, userId, key, "chat"))) return turn.reply;
  return `${turn.reply.trimEnd()}\n\n${COLD_START_QUESTIONS[dialect][key]}`;
}
