// م٤.٢ (ZAD_OR_PLAN): حارس الأرقام على أدوات المحرك. أي رقم في الرد مش جاي من نتيجة الأداة ولا من كلام العميل
// = الرد يتبدّل بنص الأداة نفسه (قالب ثابت)، مش بكلام الموديل. بيشتغل على أدوات المحرك بس، مش على كل رد.

import { checkNumbers, extractNumbers, sourceNumbers, unknownMoney } from "../_shared/or/numberGuard.ts";

/** الأدوات اللي نتيجتها حساب مضمون، ورد الموديل عليها ما يضيفش أرقام. */
export const ENGINE_TOOLS: ReadonlySet<string> = new Set(["restock_on_budget", "plan_menu", "plan_gathering_time", "safe_daily_spend", "check_medicine_reorder", "check_constraint_conflicts", "decide_restock"]);

export type EngineOutput = { tool: string; content: string };

/** نتيجة رفض/خطأ مش حساب: مالهاش قالب. */
const isRefusal = (s: string) => s.startsWith("مرفوض") || s.startsWith("مقدرتش");

/** نص الأداة من غير سطور التعليمات للموديل (آخر سطر «الأرقام دي بس…» وجمل «قول للعميل»). */
export function templateFrom(outputs: readonly EngineOutput[]): string {
  return outputs.map((o) => o.content).join("\n\n")
    .split("\n")
    .filter((l) => !l.startsWith("الأرقام دي بس") && !/قول للعميل|اسأل العميل/.test(l))
    .join("\n")
    .trim();
}

export type GuardVerdict = { reply: string; replaced: boolean; unknown: number[] };

export function guardEngineReply(reply: string, userMessage: string, outputs: readonly EngineOutput[]): GuardVerdict {
  const engine = outputs.filter((o) => ENGINE_TOOLS.has(o.tool) && !isRefusal(o.content));
  if (engine.length === 0 || !reply.trim()) return { reply, replaced: false, unknown: [] };
  const allowed = [...engine.flatMap((o) => extractNumbers(o.content)), ...extractNumbers(userMessage)];
  const verdict = checkNumbers(reply, allowed);
  if (verdict.ok) return { reply, replaced: false, unknown: [] };
  return { reply: templateFrom(engine), replaced: true, unknown: verdict.unknown };
}

/** Said when every sentence of a reply carried an amount from nowhere. */
export const NO_PRICE_REPLY = {
  ar: "مش عندي سعر موثوق دلوقتي. تحب أدوّرلك؟",
  en: "I don't have a trustworthy price for that right now. Shall I look it up?",
  tr: "Şu an bunun için güvenilir bir fiyatım yok. Araştırayım mı?",
};

export interface MoneySources {
  /** The customer's words, earlier replies, this turn's tool results and the looked-up price: amounts may be added up. */
  own: readonly string[];
  /** Other data the prompt carries: an amount may only be repeated from it. */
  data: readonly string[];
}

/** Drop the sentences and bullets that carry one of the unknown amounts. */
function without(reply: string, unknown: (text: string) => boolean): string {
  return reply.split("\n").flatMap((line) => {
    if (!unknown(line)) return [line];
    const kept = line.split(/(?<=[.!?؟])\s+/).filter((s) => !unknown(s)).join(" ");
    return /\p{L}/u.test(kept) ? [kept] : [];
  }).join("\n").replace(/\n{3,}/g, "\n\n").trim();
}

/** plan 3.4: an amount of money from nowhere gets one rewrite, and whatever still carries one is dropped. */
export async function guardMoney(
  reply: string,
  sources: MoneySources,
  rewrite: (note: string) => Promise<string | null | undefined>,
  fallback: string = NO_PRICE_REPLY.ar,
): Promise<{ reply: string; unknown: number[] }> {
  const mine = sources.own.map(sourceNumbers);
  const own = mine.flatMap((s) => s.amounts);
  const known = [...mine, ...sources.data.map(sourceNumbers)].flatMap((s) => s.known);
  const check = (text: string) => unknownMoney(text, known, own);
  const unknown = check(reply);
  if (unknown.length === 0) return { reply, unknown };
  const again = (await rewrite(
    `\n=== مبالغ من غير مصدر ===\nالرد ده فيه مبالغ مش من كلام العميل ولا من بياناته ولا من بحث: ${unknown.join("، ")}.\n` +
      `اكتبه تاني بنفس اللغة واللهجة من غير المبالغ دي ومن غير أي رقم بديل ليها، ورد بالنص بس.\n«${reply}»\n=== نهاية القسم ===\n`,
  ).catch(() => null))?.trim() || reply;
  const clean = check(again).length ? without(again, (text) => check(text).length > 0) : again;
  return { reply: clean || fallback, unknown };
}
