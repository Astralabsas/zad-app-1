// estimate_price: what the customer already paid comes before a web average.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { loadPaidRows, paidBefore } from "../zad-brain/ownPurchasePrice.ts";

/** The estimate_price answer from the customer's own receipts, or null to search the web. Never cached: it is one account's. */
export async function ownEstimate(sb: SupabaseClient, userId: string, item: string, currency: string) {
  const { data } = currency ? { data: null } : await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle();
  const cur = currency || String((data as { currency?: string | null } | null)?.currency ?? "");
  // Own receipts only: the app saves this price on the shared shopping list, and a relative's spending is not for it.
  const paid = paidBefore(await loadPaidRows(sb, userId, Date.now(), "own"), item, 0, cur);
  return paid && {
    item_name: item,
    status: "ok",
    low_price: paid.price,
    avg_price: paid.price,
    high_price: paid.price,
    currency: cur.toUpperCase(),
    summary: null,
    sources: [],
    paid_at: paid.at,
  };
}
