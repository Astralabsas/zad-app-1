// One reader for "which bills are due soon" (subscriptions + obligations), one sentence and one claim.
// The Telegram daily alert and the bill_reminder agent task both use it, so a bill is said once before
// its day and once on its day, whichever path gets there first.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { arabicCurrencyWord, daysText, isolate, sanitizeName } from "./arabicText.ts";
import { type DialectCode } from "./dialect.ts";
import { claimSend } from "./jobSends.ts";
import { nextRenewal } from "./nextRenewal.ts";

export interface DueBill {
  kind: "subscription" | "obligation";
  id: string;
  title: string;
  amount: number;
  due: string;
  daysLeft: number;
}

const DAY = 86_400_000;

/** YYYY-MM-DD from a stored value, or null when it is not a real date. */
function day(v: unknown): string | null {
  if (typeof v !== "string" || !/^\d{4}-\d{2}-\d{2}/.test(v)) return null;
  const d = v.slice(0, 10);
  return Number.isFinite(Date.parse(`${d}T00:00:00Z`)) ? d : null;
}

const addDays = (d: string, n: number) => new Date(Date.parse(`${d}T00:00:00Z`) + n * DAY).toISOString().slice(0, 10);
const dayDiff = (from: string, to: string) => Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / DAY);

/**
 * Bills due from `back` days ago up to 3 days ahead of `today` (YYYY-MM-DD). Subscriptions can reach `back`
 * days into the past (so yesterday's renewal still gets said); obligations never do.
 * A read error throws: the caller decides what silence means.
 */
export async function dueBills(sb: SupabaseClient, userId: string, today: string, back = 0): Promise<DueBill[]> {
  const [subs, obs] = await Promise.all([
    sb.from("zad_subscriptions")
      .select("id,title,amount,renewal_date,due_day,billing_cycle")
      .eq("user_id", userId)
      .eq("is_active", true),
    sb.from("zad_obligations")
      .select("id,title,amount,recurrence,due_day,due_date")
      .eq("user_id", userId)
      .eq("active", true),
  ]);
  if (subs.error) throw new Error(`zad_subscriptions: ${subs.error.message}`);
  if (obs.error) throw new Error(`zad_obligations: ${obs.error.message}`);
  const out: DueBill[] = [];
  for (const s of (subs.data ?? []) as Array<Record<string, unknown>>) {
    const cycle = String(s.billing_cycle ?? "MONTHLY").trim().toUpperCase();
    // ONE_TIME: the stored date is the only due date (dailyCards.ts does the same).
    const due = cycle === "ONE_TIME"
      ? day(s.renewal_date)
      : nextRenewal(s.renewal_date as string | null, s.due_day as number | null, cycle, addDays(today, -back));
    if (!due) continue;
    const daysLeft = dayDiff(today, due);
    if (daysLeft < -back || daysLeft > 3) continue;
    out.push({ kind: "subscription", id: String(s.id), title: String(s.title ?? ""), amount: Number(s.amount) || 0, due, daysLeft });
  }
  for (const o of (obs.data ?? []) as Array<Record<string, unknown>>) {
    const { data, error } = await sb.rpc("zad_obligation_next_due", {
      p_recurrence: o.recurrence, p_due_day: o.due_day, p_due_date: o.due_date, p_asof: today,
    });
    if (error) throw new Error(`zad_obligation_next_due: ${error.message}`);
    const due = day(data);
    if (!due) continue;
    const daysLeft = dayDiff(today, due);
    if (daysLeft < 0 || daysLeft > 3) continue;
    out.push({ kind: "obligation", id: String(o.id), title: String(o.title ?? ""), amount: Number(o.amount) || 0, due, daysLeft });
  }
  return out.sort((a, b) => (a.due < b.due ? -1 : a.due > b.due ? 1 : 0));
}

/** True when this path is the one that says it: one claim per bill, per stage, per due date. */
export function claimBill(sb: SupabaseClient, userId: string, bill: DueBill): Promise<boolean> {
  const stage = bill.daysLeft > 0 ? "ahead" : bill.daysLeft === 0 ? "today" : "passed";
  return claimSend(sb, "subscription_alerts", userId, `${bill.kind === "subscription" ? "sub" : "ob"}:${bill.id}:${stage}`, bill.due);
}

/** Subscription / obligation renewal reminder in the account's dialect with Arabic currency words for Arabic accounts. */
export function formatRenewalAlert(
  kind: "subscription" | "obligation",
  title: string,
  amount: number,
  currency: string | null,
  daysLeft: number,
  dialect: DialectCode,
): string {
  const name = isolate(sanitizeName(title));
  const rounded = Math.round((amount || 0) * 100) / 100;
  // A bill with no amount (or 0) is said without brackets.
  const hasAmount = !!amount;
  if (dialect === "EN") {
    const cur = currency && currency !== "غير معروف" ? ` ${currency}` : "";
    const amt = hasAmount ? ` (${rounded}${cur})` : "";
    if (daysLeft < 0) return `${name} was due ${daysLeft === -1 ? "yesterday" : `${-daysLeft} days ago`}${amt}`;
    const when = daysLeft === 0 ? "today" : daysLeft === 1 ? "tomorrow" : `in ${daysLeft} days`;
    const verb = kind === "subscription" ? "renews" : "is due";
    return `${name} ${verb} ${when}${amt}`;
  }
  if (dialect === "TR") {
    const cur = currency && currency !== "غير معروف" ? ` ${currency}` : "";
    const amt = hasAmount ? ` (${rounded}${cur})` : "";
    if (daysLeft < 0) return `${name} ${daysLeft === -1 ? "dün" : `${-daysLeft} gün önce`} ödenmeliydi${amt}`;
    const when = daysLeft === 0 ? "bugün" : daysLeft === 1 ? "yarın" : `${daysLeft} gün içinde`;
    const verb = kind === "subscription" ? "yenileniyor" : "ödenmeli";
    return `${name} ${when} ${verb}${amt}`;
  }
  const curWord = arabicCurrencyWord(currency);
  const amountText = isolate(`${rounded}${curWord ? ` ${curWord}` : ""}`);
  const amt = hasAmount ? ` (${amountText})` : "";
  const gulf = dialect === "SA" || dialect === "GULF";
  if (daysLeft < 0) {
    const when = daysLeft === -1 ? (gulf ? "أمس" : "امبارح") : `من ${daysText(-daysLeft)}`;
    return `${name} ${gulf ? "موعده" : "ميعاده"} فات ${when}${amt}`;
  }
  const when = daysLeft === 0
    ? (gulf ? "اليوم" : "النهارده")
    : daysLeft === 1
    ? "بكرة"
    : `بعد ${daysText(daysLeft)}`;
  const verb = kind === "subscription"
    ? (gulf ? "يتجدد" : "بيتجدد")
    : (gulf ? "موعده" : "ميعاده");
  return `${name} ${verb} ${when}${amt}`;
}

/** The bills as one message: a line per bill, then the line that asks the user to tell Zad when it is paid. */
export function billsText(bills: readonly DueBill[], currency: string | null, dialect: DialectCode): string {
  const lines = bills.map((b) => formatRenewalAlert(b.kind, b.title, b.amount, currency, b.daysLeft, dialect));
  const tail = dialect === "EN" ? "If it is paid, tell me and I will record it."
    : dialect === "TR" ? "Ödendiyse söyle, kaydedeyim."
    : dialect === "SA" || dialect === "GULF" ? "إذا اندفعت قل لي أسجلها."
    : "لو اتدفعت قولّي أسجّلها.";
  return [...lines, tail].join("\n");
}
