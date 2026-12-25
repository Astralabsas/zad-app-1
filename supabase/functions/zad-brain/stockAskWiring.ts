// 4.14: تصحيح المخزون بالسؤال. صنف اتضاف للمخزون ومفيش أي استخدام اتسجّل له → سؤال واحد هادي «استُخدم؟».
// خلف ZAD_STOCK_ASK (مقفول افتراضياً). بيركب على كرون family-morning-digest فمفيش ميجريشن. بيعدّي من pushToDevice (سقف الانتباه).
// المشتريات = zad_inventory.created_at، والاستخدام = أي زد في zad_inventory_observations للصنف بعد الإضافة.
// shortcut: مفيش مصدر «اتطبخ» ولا تاريخ صلاحية للصنف (perishDays ثابت ٣)، فبنسأل بس الأصناف اللي عمرها بين ٣ و٤ أيام (نافذة يوم مع كرون يومي). التكرار في نفس اليوم بيمنعه claimSend.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Bought, stockAsk, type Used } from "../_shared/stockAsk.ts";
import { allPages } from "../_shared/allPages.ts";
import { claimSend } from "../_shared/jobSends.ts";
import { accountsOfPart, type RunPart } from "./dailyBrain.ts";

export function stockAskEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get("ZAD_STOCK_ASK") ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

const PERISH_DAYS = 3;
const DAY = 86_400_000;

export type StockPush = (userId: string, title: string, body: string) => Promise<string>;

export async function runStockAsk(sb: SupabaseClient, push: StockPush, now: Date = new Date(), run: RunPart = {}) {
  const from = new Date(now.getTime() - (PERISH_DAYS + 1) * DAY).toISOString();
  const { data: inv } = await allPages((start, end) =>
    sb.from("zad_inventory").select("user_id,item_name,created_at,quantity,expiry_date")
      .gte("created_at", from).gt("quantity", 0).order("id").range(start, end)
  );
  // Perishables only (expiry within 7 days of adding): rice or salt after 3 days is noise.
  const rows = ((inv ?? []) as { user_id: string; item_name: string; created_at: string; expiry_date: string | null }[])
    .filter((r) => r.expiry_date && Date.parse(r.expiry_date) - Date.parse(r.created_at) <= 7 * DAY);
  const byUser = new Map<string, Bought[]>();
  for (const r of rows) {
    if (!r.user_id || !r.item_name) continue;
    byUser.set(r.user_id, [...(byUser.get(r.user_id) ?? []), { item: r.item_name, boughtAt: r.created_at, byMember: null, perishDays: PERISH_DAYS }]);
  }
  let sent = 0, skipped = 0;
  const mine = accountsOfPart([...byUser.keys()], run.part, run.parts);
  for (const uid of mine) {
    const bought = byUser.get(uid)!;
    const { data: obs } = await sb.from("zad_inventory_observations").select("item_name,observed_at")
      .eq("user_id", uid).gte("observed_at", from);
    const used: Used[] = ((obs ?? []) as { item_name: string; observed_at: string }[]).map((o) => ({ item: o.item_name, at: o.observed_at }));
    const ask = stockAsk(bought, used, now.toISOString(), []);
    if (!ask) { skipped++; continue; }
    if (!await claimSend(sb, "stock_ask", uid, "", now.toISOString().slice(0, 10))) continue;
    try { (await push(uid, "مخزونك", ask.question)) === "sent" ? sent++ : skipped++; } catch (e) {
      console.error("[stock_ask] push failed:", (e as Error).message); skipped++;
    }
  }
  return { users: mine.length, sent, skipped };
}
