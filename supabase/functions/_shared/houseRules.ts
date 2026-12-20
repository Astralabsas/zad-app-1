// 9.2 دستور البيت: القاعدة الوحيدة «الصرف من مبلغ معيّن محتاج مسؤولين اتنين». مصدر الرقم family_groups.two_ok_above
// (والحارس الفعلي في zad_decide_purchase_request، والشرط هناك >=). هنا قراية وصياغة بس: مفيش رقم مكرر ولا قاعدة جديدة.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

/** حد البيت، أو null لو القاعدة مقفولة أو القراية فشلت (السكوت = السلوك القديم). */
export async function twoOkAbove(sb: SupabaseClient, familyId: string): Promise<number | null> {
  try {
    const { data, error } = await sb.from("family_groups").select("two_ok_above").eq("id", familyId).maybeSingle();
    const n = Number((data as { two_ok_above?: unknown } | null)?.two_ok_above);
    return error || !Number.isFinite(n) || n <= 0 ? null : n;
  } catch {
    return null;
  }
}

/** نفس الحد لحساب المنادي (بيته الحالي). */
export async function twoOkAboveForUser(sb: SupabaseClient, userId: string): Promise<number | null> {
  try {
    const { data } = await sb.from("family_members").select("family_id").eq("user_id", userId).eq("is_home", true).maybeSingle();
    const family = (data as { family_id?: string } | null)?.family_id;
    return family ? await twoOkAbove(sb, family) : null;
  } catch {
    return null;
  }
}

export const needsTwoOk = (line: number | null, amount: number): boolean =>
  line !== null && Number.isFinite(amount) && amount >= line;

const DIGITS = "٠١٢٣٤٥٦٧٨٩";
/** مبالغ مكتوبة في نص حر: رقم + (ألف أو آلاف أو مليون) + كلمة عملة. ماعدا كده مش مبلغ (تاريخ، تليفون، عدد). */
export function amountsIn(text: string): number[] {
  const t = text.replace(/[٠-٩]/g, (d) => String(DIGITS.indexOf(d))).replace(/(\d)[,٬](?=\d{3})/g, "$1");
  const out: number[] = [];
  for (const m of t.matchAll(/(\d+(?:\.\d+)?)\s*(ألف|الف|آلاف|الاف|ألاف|k|مليون)?\s*(جنيه|جنية|ج(?![\u0621-\u064A])|ريال|درهم|دينار|دولار|egp|sar|aed|usd|kwd)/gi)) {
    out.push(Number(m[1]) * (m[2] === "مليون" ? 1_000_000 : m[2] ? 1000 : 1));
  }
  return out;
}

export const twoOkNote = (line: number): string =>
  `حد البيت للصرف ${line}: اللي بالمبلغ ده أو أكتر محتاج موافقة مسؤولين اتنين، فده مش قرار متخد ولا تقول إنه اتوافق عليه. ` +
  "الصرف نفسه بيعدّي على باب موافقة المسؤولين.";
