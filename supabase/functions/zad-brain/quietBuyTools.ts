// 4.2 quiet_reason + 4.17 buy_talk: أداتين قراية بس. الأرقام من نفس مصادر decision_impact (monthlyAverages) وzad_budget_state.
import type { Send } from "../_shared/quietReason.ts";

export const buyTalkEnabled = (): boolean => Deno.env.get("ZAD_BUY_TALK") === "1";

export const QUIET_REASON_INTENT = /ليه (ماقولتليش|ما قولتليش|مقولتليش|ما قلتلي|ما نبهتني|مانبهتنيش)|ما وصلنيش تنبيه|ماوصلنيش تنبيه|لم يصلني تنبيه|ما وصلني تنبيه/;
export const BUY_TALK_INTENT = /(بفكر|ناوي|عايز|اريد|أريد|افكر|أفكر) (اشتري|أشتري|اشتر|أشتر)/;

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
