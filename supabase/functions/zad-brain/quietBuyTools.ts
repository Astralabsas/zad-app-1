// 4.2 quiet_reason + 4.17 buy_talk: أداتين قراية بس. الأرقام من نفس مصادر decision_impact (monthlyAverages) وzad_budget_state.
import type { Send } from "../_shared/quietReason.ts";

export const buyTalkEnabled = (): boolean => Deno.env.get("ZAD_BUY_TALK") === "1";

export const QUIET_REASON_INTENT = /(?:ليه|ليش) (ماقولتليش|ما قولتليش|مقولتليش|ما قلتلي|ما نبهتني|مانبهتنيش)|ما وصلنيش تنبيه|ماوصلنيش تنبيه|لم يصلني تنبيه|ما وصلني تنبيه/;
// Intent to buy (not a past purchase): "بفكر/ناوي/أبغى/أبي/عايزة أشتري"، "أقدر أشتري؟"، "نجيب…؟"، "يستاهل/تستاهل/غالي؟".
export const BUY_TALK_INTENT = /(?<!\p{L})(بفكر|ناوي|ناوية|عايز|عايزة|عاوز|عاوزة|اريد|أريد|افكر|أفكر|أبغى|ابغى|أبي|ابي|نبي|نبغى|نبغي|ودي|نفسي|أقدر|اقدر|ينفع|هل) ?((?:اشتري|أشتري|نشتري|أجيب|اجيب|نجيب)(?:ه|ها|هم)?|اشتر|أشتر)(?!\p{L})|(?<!\p{L})(يستاهل|تستاهل|يستحق|تستحق|يسوى|تسوى|غالي|غالية)(?!\p{L})[^.!؟?]{0,30}[؟?]|^(أشتري|اشتري|نشتري|أجيب|نجيب)(?:ه|ها|هم)?(?!\p{L}) .{0,40}((ولا|أو) (لا|لأ)|[؟?])/u;

type Row = { sent_at: string; title: string | null; held: boolean | null; critical: boolean | null };

// zad_attention_sends مافيهوش priority: الحرجة high والباقي normal.
export function sendsFromRows(rows: Row[]): Send[] {
  return rows.filter((r) => r.sent_at && !Number.isNaN(Date.parse(r.sent_at))).map((r) => ({
    at: r.sent_at, title: r.title, held: !!r.held, critical: !!r.critical, priority: r.critical ? "high" : "normal",
  }));
}

/** money = null لو مفيش رصيد؛ emergencyMin صفر لأن مفيش مصدر ليه. */
export function moneyFrom(available: unknown, avg: { income: number; spend: number } | null) {
  const free = Number(available);
  if (!Number.isFinite(free)) return null;
  return { free, monthlySaving: avg ? Math.max(0, avg.income - avg.spend) : 0, emergencyMin: 0 };
}
