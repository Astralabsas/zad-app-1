// E27d: action=brain_lab — معمل عقل زاد. بيكشف للتطبيق حسابين موجودين على السيرفر من زمان وماكانش ليهم باب:
//   kind=resilience: «لو دفعت كذا، البيت يصمد كام شهر؟» = decisionImpact.ts (projectDecision + monthRunway) على تاريخ البيت الفعلي.
//   kind=basket: «أرخص سلة من قايمتي» = _shared/or/basketMilp.ts على أسعار whereToBuy (أرضية الـ٣ بيوت، المحلات، العروض).
// الاتنين حساب بس: مفيش كتابة ولا فلوس بتتحرك ولا موديل ولا كوتة. القاصر مالوش معمل (مفيش حاجة تخصه فيه).
// توزيع المهام (chore_plan) له action لوحده من قبل كده.

import { acceptStoredDeal } from "../_shared/dealFreshness.ts";
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.45.6";
import type { SupabaseClient as SharedClient } from "jsr:@supabase/supabase-js@2";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { type BasketInput, type BasketResult, planBasket } from "../_shared/or/basketMilp.ts";
import { homeMap } from "../zad-brain/crowdFloor.ts";
import { monthlyAverages, monthRunway, projectDecision } from "../zad-brain/decisionImpact.ts";
import { storeKey } from "../zad-brain/shared.ts";
import { type WhereDeal, type WhereReport, whereToBuy, type WhereToBuy, WHERE_WINDOW_DAYS } from "../zad-brain/whereToBuy.ts";

type Row = Record<string, unknown>;
interface Out { status: number; body: Row }

const r2 = (n: number) => Math.round(n * 100) / 100;

export interface ListItem { name: string; qty: number }

/**
 * سلة المحلات من اللي whereToBuy قدر يقوله لكل صنف: سعر المحل (لو الأرضية اتحققت) وعروض المحلات. أرخص سعر للمحل في الصنف.
 * الصنف اللي مفيش له سعر موثوق بيفضل من غير عرض فـplanBasket بيحطه «مش متاح»، مش سعر مخترع.
 */
export function basketInputFrom(items: readonly ListItem[], found: ReadonlyMap<string, WhereToBuy>, maxStores?: number): BasketInput {
  const stores = new Map<string, { name: string; offers: Record<string, { price: number }> }>();
  const offer = (store: string, item: string, price: number) => {
    const key = storeKey(store);
    if (!key || !(price > 0)) return;
    const s = stores.get(key) ?? { name: store.trim(), offers: {} };
    const had = s.offers[item]?.price;
    if (had === undefined || price < had) s.offers[item] = { price };
    stores.set(key, s);
  };
  for (const it of items) {
    const w = found.get(it.name);
    if (!w) continue;
    for (const s of w.stores) if (s.price !== null) offer(s.store, it.name, s.price);
    for (const d of w.deals) offer(d.store, it.name, d.price);
  }
  return { items: items.map((i) => ({ name: i.name, qty: i.qty })), stores: [...stores.values()], maxStores };
}

export interface BasketView {
  path: BasketResult["path"];
  fallback_reason: BasketResult["fallbackReason"] | null;
  lines: Array<{ item: string; store: string; qty: number; unit_price: number; cost: number }>;
  unavailable: string[];
  stores_used: string[];
  total: number;
  fees: number;
}

export function basketView(r: BasketResult): BasketView {
  return {
    path: r.path,
    fallback_reason: r.fallbackReason ?? null,
    lines: r.lines.map((l) => ({ item: l.item, store: l.store, qty: l.qty, unit_price: r2(l.unitPrice), cost: r2(l.cost) })),
    unavailable: r.unavailable,
    stores_used: r.storesUsed,
    total: r2(r.total),
    fees: r2(r.fees),
  };
}

async function isMinor(sb: SupabaseClient, userId: string): Promise<boolean> {
  const { data, error } = await sb.rpc("zad_is_minor_user", { p_who: userId });
  // لو مانعرفش، نقفل: مفيش أرقام بيت لقاصر.
  return error ? true : data === true;
}

async function resilience(sb: SupabaseClient, userId: string, input: Row): Promise<Out> {
  const [{ data: txns, error: txErr }, { data: state, error: stErr }, { data: me }] = await Promise.all([
    sb.from("zad_transactions").select("amount,is_expense,txn_kind,created_at").eq("user_id", userId)
      .gte("created_at", new Date(Date.now() - 95 * 86_400_000).toISOString()).limit(2000),
    sb.rpc("zad_budget_state", { p_user: userId }),
    sb.from("zad_users").select("currency").eq("id", userId).maybeSingle(),
  ]);
  if (txErr || stErr) return { status: 500, body: { ok: false, reason: "read_failed" } };
  const avg = monthlyAverages((txns ?? []) as Array<{ amount: number | null; is_expense: boolean | null; txn_kind: string | null; created_at: string }>);
  if (avg.historyDays === 0) return { status: 200, body: { ok: true, kind: "resilience", empty: "no_history" } };
  const st = (state ?? {}) as { balance?: number; available?: number | null; days_left?: number | null; currency?: string };
  const impact = projectDecision({
    opening: Number(st.balance ?? 0),
    avgMonthlyIncome: avg.income, avgMonthlySpend: avg.spend, historyDays: avg.historyDays,
    decision: {
      one_time_cost: Number(input.one_time_cost) || 0,
      monthly_cost: Number(input.monthly_cost) || 0,
      monthly_income_change: Number(input.monthly_income_change) || 0,
    },
    months: Number(input.months) || 6,
  });
  if (!impact) return { status: 200, body: { ok: true, kind: "resilience", empty: "no_decision" } };
  const thisMonth = monthRunway({ cost: Number(input.one_time_cost) || 0, available: st.available, daysLeft: st.days_left });
  return {
    status: 200,
    body: {
      ok: true, kind: "resilience", currency: (me as { currency?: string | null } | null)?.currency ?? "",
      averages: { monthly_income: avg.income, monthly_spend: avg.spend, history_days: avg.historyDays },
      opening_balance: Number(st.balance ?? 0),
      this_month: thisMonth,
      ...impact,
    },
  };
}

async function basket(sb: SupabaseClient, userId: string): Promise<Out> {
  const familyId = await householdFamilyId(sb as unknown as SharedClient, userId);
  const [{ data: list, error: listErr }, { data: me }, { data: profile }] = await Promise.all([
    sb.from("zad_shopping_list").select("item_name,quantity").or(householdFilter(userId, familyId)).eq("is_purchased", false).limit(30),
    sb.from("zad_users").select("currency,country").eq("id", userId).maybeSingle(),
    sb.from("zad_customer_profile").select("city").eq("user_id", userId).maybeSingle(),
  ]);
  if (listErr) return { status: 500, body: { ok: false, reason: "read_failed" } };
  const items: ListItem[] = ((list ?? []) as Array<{ item_name: string | null; quantity: number | null }>)
    .filter((r) => r.item_name && r.item_name.trim().length >= 2)
    .map((r) => ({ name: r.item_name!.trim(), qty: Math.max(1, Number(r.quantity) || 1) }));
  if (items.length === 0) return { status: 200, body: { ok: true, kind: "basket", empty: "no_list" } };

  const currency = (me as { currency?: string | null } | null)?.currency ?? "";
  const country = (me as { country?: string | null } | null)?.country ?? "";
  const city = (profile as { city?: string | null } | null)?.city ?? null;
  const [{ data: reports, error: repErr }, { data: deals }] = await Promise.all([
    sb.from("zad_crowd_price_index").select("item_name,store_name,price,timestamp,user_id,location")
      .eq("source", "crowdsource").eq("currency", currency).not("store_name", "is", null)
      .gte("timestamp", new Date(Date.now() - WHERE_WINDOW_DAYS * 86_400_000).toISOString())
      .order("timestamp", { ascending: false }).limit(1500),
    /^[A-Z]{2}$/.test(country)
      ? sb.from("zad_deals").select("store,item_name,price,price_before,valid_until,source_kind,source_url").eq("country", country)
        .gt("expires_at", new Date().toISOString()).limit(400)
      : Promise.resolve({ data: [] as WhereDeal[] }),
  ]);
  if (repErr) return { status: 500, body: { ok: false, reason: "read_failed" } };
  const rows = (reports ?? []) as WhereReport[];
  const homes = await homeMap(sb as unknown as SharedClient, rows.map((r) => r.user_id ?? ""));
  const found = new Map<string, WhereToBuy>();
  for (const it of items) found.set(it.name, whereToBuy(it.name, rows, ((deals ?? []) as Array<WhereDeal & { source_kind: string; source_url: string | null }>).filter((d) => acceptStoredDeal(d, new Date())), Date.now(), homes, city));
  const result = await planBasket(basketInputFrom(items, found, 3));
  return { status: 200, body: { ok: true, kind: "basket", currency, items: items.length, ...basketView(result) } };
}

export async function brainLab(sb: SupabaseClient, callerId: string, payload: unknown): Promise<Out> {
  const p = (payload && typeof payload === "object" ? payload : {}) as Row;
  if (p.kind !== "resilience" && p.kind !== "basket") return { status: 400, body: { ok: false, reason: "bad_kind" } };
  if (await isMinor(sb, callerId)) return { status: 403, body: { ok: false, reason: "not_allowed" } };
  return p.kind === "resilience" ? await resilience(sb, callerId, p) : await basket(sb, callerId);
}
