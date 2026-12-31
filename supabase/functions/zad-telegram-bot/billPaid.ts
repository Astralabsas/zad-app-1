// «دفعته» / «لسه» under a bill reminder. The bill and its due date travel in callback_data; the money is written by
// zad-brain (agent_confirm) with one key per bill and due date, so a second press never records it twice.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isolate, sanitizeName } from "../_shared/arabicText.ts";
import type { DialectCode } from "../_shared/dialect.ts";
import { claimBill, type DueBill } from "../_shared/dueBills.ts";
import { claimSend } from "../_shared/jobSends.ts";
import { categoryForCharge } from "../zad-brain/appByVoice.ts";
import type { InlineKeyboardButton } from "./telegram.ts";

const UUID = "[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}";
const PRESS = new RegExp(`^bp:([so]):(${UUID}):(\\d{4}-\\d{2}-\\d{2})$`);
export const BILL_LATER = "bp:later";

type BillRef = Pick<DueBill, "kind" | "id" | "title" | "due">;

function words(dialect: DialectCode) {
  if (dialect === "EN") {
    return {
      paid: "Paid", later: "Not yet", laterReply: "Okay, nothing recorded.", recorded: "Done",
      already: "That one is already recorded. Nothing was added.", gone: "That bill is no longer active. Nothing was recorded.",
      failed: "I did not record it",
      ask: (t: string) => `How much did you pay for ${t}? Write it like “paid 200 for ${t}” and I will record it.`,
    };
  }
  if (dialect === "TR") {
    return {
      paid: "Ödedim", later: "Henüz değil", laterReply: "Tamam, bir şey kaydetmedim.", recorded: "Tamam",
      already: "Bu zaten kayıtlı. Yeni bir şey eklemedim.", gone: "Bu fatura artık aktif değil. Bir şey kaydetmedim.",
      failed: "Kaydedemedim",
      ask: (t: string) => `${t} için ne kadar ödediniz? Şöyle yazın: “${t} için 200 ödedim”, ben de kaydedeyim.`,
    };
  }
  const gulf = dialect === "SA" || dialect === "GULF";
  return {
    paid: "دفعته", later: gulf ? "مو بعد" : "لسه", laterReply: gulf ? "تمام، ما سجلت شي." : "تمام، ماسجلتش حاجة.",
    recorded: "تمام",
    already: gulf ? "هذي متسجلة من قبل، ما أضفت شي." : "دي متسجلة قبل كده، ماضفتش حاجة.",
    gone: gulf ? "هذي ما عادت شغالة، ما سجلت شي." : "دي مابقتش شغالة، ماسجلتش حاجة.",
    failed: gulf ? "ما سجلتها" : "ماسجلتهاش",
    ask: (t: string) =>
      gulf ? `كم دفعت في ${t}؟ اكتبها كذا: «دفعت 200 ${t}» وأنا أسجلها.` : `دفعت كام في ${t}؟ اكتبها كده: «دفعت ٢٠٠ ${t}» وأنا أسجلها.`,
  };
}

/** One «دفعته» row per bill (named when there is more than one), then one «لسه» row. */
export function billKeyboard(bills: readonly BillRef[], dialect: DialectCode): InlineKeyboardButton[][] {
  const w = words(dialect);
  const rows = bills.map((b) => [{
    text: bills.length > 1 ? `${w.paid}: ${sanitizeName(b.title).slice(0, 30)}` : w.paid,
    callback_data: `bp:${b.kind === "subscription" ? "s" : "o"}:${b.id}:${b.due}`,
  }]);
  return rows.length ? [...rows, [{ text: w.later, callback_data: BILL_LATER }]] : [];
}

/** The `bills` of a realtime_push payload: only well-formed entries become buttons. */
export function payloadBills(raw: unknown): BillRef[] {
  return (Array.isArray(raw) ? raw as Array<Partial<BillRef> | null> : []).filter((b): b is BillRef =>
    !!b && (b.kind === "subscription" || b.kind === "obligation") && typeof b.title === "string" &&
    PRESS.test(`bp:s:${b.id}:${b.due}`)
  );
}

/** The message's buttons without the pressed bill's («لسه» leaves with the last one). `bp:later` removes them all. */
export function rowsAfterBillPress<T extends object>(rows: readonly T[][], data: string): T[][] {
  const of = (b: T) => String((b as { callback_data?: string }).callback_data ?? "");
  const id = PRESS.exec(data)?.[2];
  const left = rows.filter((r) => !r.some((b) => of(b) === data || (data === BILL_LATER ? of(b).startsWith("bp:") : of(b).includes(`:${id}:`))));
  return left.some((r) => r.some((b) => PRESS.test(of(b)))) ? left : left.filter((r) => !r.some((b) => of(b) === BILL_LATER));
}

export type Confirm = (
  userId: string,
  tool: string,
  input: Record<string, unknown>,
  eventId: string,
) => Promise<{ ok: boolean; summary?: string }>;

/**
 * null = not a bill button. `reply: null` = the id is not this user's: nothing happens.
 * `settled` = the bill's buttons can go; a failed write keeps them so the press can be repeated.
 */
export async function pressBill(
  sb: SupabaseClient,
  userId: string,
  data: string,
  dialect: DialectCode,
  confirm: Confirm,
): Promise<{ reply: string | null; settled: boolean } | null> {
  const w = words(dialect);
  if (data === BILL_LATER) return { reply: w.laterReply, settled: true };
  const press = PRESS.exec(data);
  if (!press) return null;
  const [, k, id, due] = press;
  const sub = k === "s";
  const { data: found, error } = await sb.from(sub ? "zad_subscriptions" : "zad_obligations")
    .select(sub ? "title,amount,is_active,renewal_date" : "title,amount,active,kind")
    .eq("id", id).eq("user_id", userId).maybeSingle();
  if (error) {
    console.error("[bill_paid] read failed:", error.message);
    return { reply: w.failed, settled: false };
  }
  const row = found as { title: string; amount: number; is_active?: boolean; active?: boolean; renewal_date?: string | null; kind?: string } | null;
  if (!row) return { reply: null, settled: false };
  const ref = `${sub ? "sub" : "ob"}:${id}`;
  const { data: marked } = await sb.from("zad_job_sends").select("job")
    .eq("job", "bill_paid").eq("user_id", userId).eq("ref", ref).eq("day", due).maybeSingle();
  // A renewal date already past this due date means it was paid from the app or the chat.
  if (marked || (sub && String(row.renewal_date ?? "").slice(0, 10) > due)) return { reply: w.already, settled: true };
  if (!(sub ? row.is_active : row.active)) return { reply: w.gone, settled: true };
  const name = isolate(sanitizeName(row.title));
  const amount = Number(row.amount) || 0;
  if (amount <= 0) return { reply: w.ask(name), settled: true };

  const done = await confirm(
    userId,
    sub ? "mark_subscription_paid" : "log_transaction",
    sub
      ? { title: row.title, amount, due_date: due }
      : { title: row.title, amount, txn_kind: "expense", category: categoryForCharge({ type: row.kind === "installment" ? "installment" : "bill" }) },
    `tg-bill:${k}:${id}:${due}`,
  );
  if (!done.ok) {
    const why = String(done.summary ?? "").replace(/^مرفوض:\s*/, "").split(/(?<=[.!؟?])\s/)[0]?.trim();
    return { reply: why ? `${w.failed}: ${why}` : `${w.failed}.`, settled: false };
  }
  await claimSend(sb, "bill_paid", userId, ref, due);
  // Obligations have no "paid" state: taking the remaining stages is what stops reminders for this due date.
  for (const daysLeft of [1, 0, -1]) {
    await claimBill(sb, userId, { kind: sub ? "subscription" : "obligation", id, title: row.title, amount, due, daysLeft });
  }
  return { reply: `${w.recorded}: ${done.summary ?? name}`, settled: true };
}
