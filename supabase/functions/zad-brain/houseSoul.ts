// houseSoul.ts — 3.8 «روح زاد»: طول الرد ونبرته من رسالة العضو ووقته، «قصة البيت» فقرة قصيرة بتتجدد بالليل،
// وحارس عبارات الآلة. الكل ورا ZAD_SOUL=1 (الافتراضي مقفول؛ الرجوع = شيل المتغير).
export const soulEnabled = (): boolean => Deno.env.get("ZAD_SOUL") === "1";

export const HOUSE_STORY_SCOPE = "house_story";
export const HOUSE_STORY_MAX = 400;

export type ReplyStyle = { length: "tiny" | "short" | "normal"; tone: "plain" | "calm" };

const AR_DIGITS = /[٠-٩]/g;
const toLatin = (s: string) => s.replace(AR_DIGITS, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d)));
const FEELINGS = /تعبان|تعبانه|تعبانة|زهقان|زهقانه|زهقانة|مخنوق|مخنوقة|قلقان|قلقانة|مش قادر|مش قادرة|حزين|زعلان|منهار|ضغط عليا|اتخنقت/;
const LOG_VERB = /^\s*(سجل|سجّل|اضف|أضف|ضيف|اكتب)\s/;
// shortcut: رقم + كلمة بس (≤ ٤ كلمات) = أمر تسجيل؛ جملة أطول فيها رقم بتفضل عادية.
const AMOUNT_ITEM = /^\s*(?:\d+(?:\.\d+)?\s+[\p{L}]+|[\p{L}]+\s+\d+(?:\.\d+)?)\s*$/u;

export function replyStyle(message: string, localHour: number): ReplyStyle {
  const m = toLatin(message.trim());
  const night = localHour >= 23 || localHour < 5;
  if (FEELINGS.test(m)) return { length: night ? "short" : "normal", tone: "calm" };
  if ((LOG_VERB.test(m) && m.split(/\s+/).length <= 8) || AMOUNT_ITEM.test(m)) return { length: "tiny", tone: "plain" };
  return { length: night ? "short" : "normal", tone: "plain" };
}

/** سطر تعليمات واحد للبرومبت من الأسلوب. */
export function replyStyleLine(s: ReplyStyle): string {
  if (s.length === "tiny") return "**أسلوب الرد**: ده أمر تسجيل — أكّد في ٣ كلمات بالكتير («تمام، اتسجّل»)، من غير شرح ولا سؤال.";
  const calm = s.tone === "calm" ? "العميل متضايق: اهدى، اسمعه الأول بجملة دافية من غير نصايح ولا أرقام ولا هزار، " : "";
  return `**أسلوب الرد**: ${calm}${s.length === "short" ? "الوقت متأخر: جملتين بالكتير." : "على قد كلامه."}`;
}

const CLICHE_OPENER = /^\s*(?:بصفتي|كمساعد|كمساعدك|as an ai|as your assistant|as a (?:virtual|digital) assistant)[^،,.:\n]*[،,.:]\s*/iu;
/** بيشيل افتتاحية «بصفتي مساعدك…» من أول الرد (لو الرد كله هي، بيفضل زي ما هو). */
export function stripClicheOpener(reply: string): string {
  const out = reply.replace(CLICHE_OPENER, "");
  return /[\p{L}\p{N}]/u.test(out) ? out : reply;
}

/** قالب رخيص من ملاحظات موجودة (household_profile + trait): من غير موديل. "" لو مفيش حاجة. */
export function buildHouseStory(notes: readonly string[]): string {
  const parts = notes.map((n) => n.trim().replace(/[.\s]+$/, "")).filter(Boolean);
  const out: string[] = [];
  let len = 0;
  for (const p of parts) {
    if (len + p.length + 2 > HOUSE_STORY_MAX) break;
    out.push(p);
    len += p.length + 2;
  }
  return out.length ? out.join(". ") + "." : "";
}

/** سطور قواعد البرومبت (فاضية والفلاج مقفول). */
export function soulRules(snap: { soul_reply_line?: string | null; house_story?: string | null } | null | undefined): Array<string | null> {
  if (!soulEnabled()) return [];
  const story = snap?.house_story?.trim().slice(0, HOUSE_STORY_MAX);
  return [
    snap?.soul_reply_line ?? null,
    story ? `**قصة البيت** (فهم داخلي، ماتقولهاش كأنها ملف): ${story}` : null,
    "ممنوع «بصفتي مساعدك» و«كمساعد ذكي» وأمثالهم.",
  ];
}
