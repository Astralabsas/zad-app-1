// قاعدة المالك: بعد كل صرف كاش، «اتسجّل، فاضل كام». الرقم من الدفتر (zad_cash_balance)، ولو القراية وقعت مفيش
// ذيل خالص بدل رقم مخترع.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

/** ذيل الرد: « — فاضل معاك X كاش». `known` = الرقم اللي الباب رجّعه (cash_after) لو موجود. */
export async function cashLeftNote(sb: SupabaseClient, userId: string, known?: unknown): Promise<string> {
  let value = known;
  if (value === null || value === undefined) {
    const { data, error } = await sb.rpc("zad_cash_balance", { p_user: userId });
    if (error) console.error("[cash_left] balance read failed:", error.message);
    value = error ? null : data;
  }
  if (value === null || value === undefined || !Number.isFinite(Number(value))) return "";
  const left = Math.round(Number(value) * 100) / 100;
  // A negative pocket means money came in unrecorded: ask, never say «فاضل معاك -1200».
  return left < 0 ? " — كام فاضل معاك كاش فعلاً؟" : ` — فاضل معاك ${left} كاش`;
}
