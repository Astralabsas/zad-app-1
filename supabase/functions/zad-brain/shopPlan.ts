// «أشتري إيه ومنين وإيه الأرخص؟»: the whole list in one answer, from the tables, before the model. There was one tool per
// item, another for the shops and none for the list, so the free model answered in general words.
//
// What is low comes from the same judge as the nightly list; a price is said with its shop and where it came from, or
// «مش معروف». The price floor of three homes stays in whereToBuy.ts.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { acceptStoredDeal } from "../_shared/dealFreshness.ts";
import { homeMap } from "./crowdFloor.ts";
import { plain } from "./familyQuestion.ts";
import { lowStockToAdd } from "./lowStock.ts";
import { medicineLow, type MedicineRow } from "./medicineStock.ts";
import { loadPaidRows, paidBefore } from "./ownPurchasePrice.ts";
import { loadRestockJudge } from "./restockJudge.ts";
import { sameStore } from "./shared.ts";
import { dealCountry, NEARBY_POINT_MAX_AGE_DAYS } from "./tasteDeals.ts";
import { savedPrices, webPrice } from "./webPrice.ts";
import { type WhereDeal, type WhereReport, WHERE_WINDOW_DAYS, whereToBuy } from "./whereToBuy.ts";

const WHAT = "(?:ايه|اي|وش|ايش|شو|شنو)";
const BUY = "(?:اشتري|نشتري|اجيب|نجيب|اتسوق|نتسوق)";
const BUY_WHAT = new RegExp(`(?:^| )[وه]?(?:${BUY} ${WHAT}|${WHAT} (?:اللي )?(?:لازم |محتاج |محتاجين |المفروض )?${BUY})(?= |$)`);
const MISSING = new RegExp(`(?:^| )[وف]?(?:${WHAT} (?:هو |هي )?(?:اللي )?(?:ال)?(?:ناقص|ناقصه|ناقصني|ناقصنا|نواقص)|(?:ناقص|ناقصني|ناقصنا) ${WHAT}|(?:ال)?نواقص|(?:ال)?ناقص (?:ال)?(?:ضروري|مهم))(?= |$)`);
const WHERE = /(?:^| )[وفب]?(?:من ?ين|من فين|من وين|فين|وين|(?:ال)?محل|(?:ال)?محلات|(?:ال)?سوبر ?ماركت|(?:ال)?ارخص|(?:ال)?اوفر)(?= |$)/;
const SHOP_PLAN = /(?:^| )(?:خطه|قايمه|قائمه|لسته) (?:ل|لل|ال)?(?:شرا|شراء|تسوق|مشتريات|مشترياتي|سوق|سوبر ?ماركت)(?= |$)/;
const ASKS = /(?:^| )(?:اعمل|اعملي|اعمليلي|اعمللي|عايز|عايزه|عاوز|عاوزه|ابي|ابغي|ابغا|محتاج|محتاجه|ممكن|سوي|سويلي|سولي|هات|اديني|عطني|رتبلي|جهزلي)(?= |$)/;
/** Another matter: a present, clothes, a car, money that is short, a medicine asked for by name. */
const OTHER = /(?:^| )[وفبل]?(?:ال|لل)?(?:هديه|هدايا|عيد|لبس|هدوم|ملابس|فستان|جزمه|موبايل|جوال|تليفون|لابتوب|عربيه|سياره|شقه|دهب|ذهب|اسهم|فلوس|مبلغ|قرض|دوا|دواء|علاج|برشام)(?= |$)/;

/** Asks for the shopping list with its shops or prices. «ألاقي الزيت فين؟» names one thing and stays where_to_buy's. */
export function asksShopPlan(said: string): boolean {
  const p = plain(said);
  if (p.length > 160 || OTHER.test(p)) return false;
  return (SHOP_PLAN.test(p) && (ASKS.test(p) || WHERE.test(p))) || ((BUY_WHAT.test(p) || MISSING.test(p)) && WHERE.test(p));
}

export interface PlanItem {
  name: string;
  /** What this home paid last, in the same currency. */
  paid?: { price: number; at: string | null } | null;
  /** The cheapest price known in a shop, with what it was read from. */
  best?: { shop: string; price: number; from: string; what?: string } | null;
}
export interface NearShop { name: string; distance_meters: number }
export interface ShopPlan {
  medicines: string[];
  low: PlanItem[];
  listed: PlanItem[];
  /** Things past the limit, by name only. */
  more: string[];
  currency: string;
  near: NearShop[];
  /** How old the point is; null = no point, or one too old to use. */
  pointHours: number | null;
}

const MAX_ITEMS = 10;
const day = (iso: string | null | undefined) => iso ? iso.slice(0, 10) : "";
/** The map answers 0 when it did not measure. */
const far = (m: number) => m <= 0 ? "" : m >= 1000 ? `، حوالي ${(m / 1000).toFixed(1)} كم` : `، حوالي ${Math.max(50, Math.round(m / 50) * 50)} متر`;

function line(i: PlanItem, p: ShopPlan): string {
  const said: string[] = [];
  if (i.best) {
    const near = p.near.some((n) => sameStore(n.name, i.best!.shop));
    said.push(`أرخص سعر أعرفه ${i.best.price} ${p.currency} في ${i.best.shop}${i.best.what ? ` («${i.best.what}»)` : ""}، ${i.best.from}${near ? "، وفيه فرع قريب منك" : ""}`);
  }
  if (i.paid) said.push(`آخر مرة اتدفع فيه ${i.paid.price} ${p.currency}${i.paid.at ? ` يوم ${day(i.paid.at)}` : ""}`);
  return `• ${i.name}: ${said.length ? said.join(". ") : "سعره مش معروف عندي"}`;
}

/** [telegram]: how this person can send where they are. */
export function shopPlanText(p: ShopPlan, telegram: boolean): string {
  const all = [...p.low, ...p.listed], out: string[] = [];
  if (!all.length && !p.medicines.length) {
    return "مفيش حاجة ناقصة عندي: القايمة فاضية ومخزن البيت مفيهوش حاجة خلصت. قولي إيه اللي خلص عندكم، وأنا أرتبه بالأسعار والمحلات.";
  }
  if (p.medicines.length) out.push(`الأول الدوا، قرب يخلص أو خلص: ${p.medicines.join("، ")}. ده من الصيدلية ومايتأجلش.`);
  if (p.low.length) out.push(["ناقص فعلاً في البيت:", ...p.low.map((i) => line(i, p))].join("\n"));
  if (p.listed.length) out.push([p.low.length ? "وعلى القايمة كمان:" : "على القايمة:", ...p.listed.map((i) => line(i, p))].join("\n"));
  if (p.more.length) out.push(`وكمان: ${p.more.slice(0, 15).join("، ")}.`);

  const shops = new Map<string, string[]>();
  for (const i of all) if (i.best) shops.set(i.best.shop, [...(shops.get(i.best.shop) ?? []), i.name]);
  const [most] = [...shops].sort((a, b) => b[1].length - a[1].length);
  if (most && most[1].length > 1) out.push(`لو مشوار واحد: ${most[0]}، فيه ${most[1].length} من ${all.length} بأرخص سعر أعرفه (${most[1].join("، ")}).`);

  if (p.near.length) {
    const old = p.pointHours !== null && p.pointHours > 14 ? ` (على آخر مكان أعرفه، من ${p.pointHours < 48 ? "يوم" : `${Math.round(p.pointHours / 24)} أيام`})` : "";
    out.push([`أقرب محلات ليك${old}:`, ...p.near.slice(0, 4).map((n) => `• ${n.name}${far(n.distance_meters)}`)].join("\n"));
  } else if (p.pointHours === null) {
    out.push(telegram
      ? "ومش عارف مكانك، فالأقرب مش معروف عندي. شارك موقعك هنا من علامة المشبك، واسألني تاني."
      : "ومش عارف مكانك، فالأقرب مش معروف عندي. افتح «القريب منك» في التطبيق وحدد مكانك، واسألني تاني.");
  } else out.push("ودورت على محلات حواليك ومالقيتش نتيجة دلوقتي.");
  return out.join("\n\n");
}

type Search = (action: string, payload: Record<string, unknown>) => Promise<unknown>;

/** Reports and offers that say where a thing is sold, for the customer's country, currency and city. */
export async function loadWhere(sb: SupabaseClient, userId: string, currency: string, country: string) {
  const [{ data: profile }, { data: reports, error }, { data: deals }] = await Promise.all([
    sb.from("zad_customer_profile").select("city").eq("user_id", userId).maybeSingle(),
    sb.from("zad_crowd_price_index").select("item_name,store_name,price,timestamp,user_id,location")
      .eq("source", "crowdsource").eq("currency", currency).not("store_name", "is", null)
      .gte("timestamp", new Date(Date.now() - WHERE_WINDOW_DAYS * 86_400_000).toISOString())
      .order("timestamp", { ascending: false }).limit(1500),
    /^[A-Z]{2}$/.test(country)
      ? sb.from("zad_deals").select("store,item_name,price,price_before,valid_until,source_kind,source_url")
        .eq("country", country).gt("expires_at", new Date().toISOString()).limit(400)
      : Promise.resolve({ data: [] as WhereDeal[] }),
  ]);
  const rows = (reports ?? []) as WhereReport[];
  return {
    error, rows, homes: await homeMap(sb, rows.map((r) => r.user_id ?? "")), city: (profile as { city?: string | null } | null)?.city ?? null,
    deals: ((deals ?? []) as Array<WhereDeal & { source_kind: string; source_url: string | null }>).filter((d) => acceptStoredDeal(d, new Date())),
  };
}

export async function loadShopPlan(sb: SupabaseClient, userId: string, search: Search, now = Date.now()): Promise<ShopPlan> {
  const familyId = await householdFamilyId(sb, userId), mine = householdFilter(userId, familyId);
  const [user, list, pantry, meds, occasional, isDue, paid] = await Promise.all([
    sb.from("zad_users").select("country,currency,travel_country,travel_since,last_lat,last_lon,last_location_at").eq("id", userId).maybeSingle(),
    sb.from("zad_shopping_list").select("item_name").or(mine).eq("is_purchased", false).limit(100),
    sb.from("zad_inventory").select("item_name,quantity,low_stock_threshold,category,restock_mode,restock_cycle_days,created_at").or(mine).limit(500),
    sb.from("zad_pharmacy_items").select("name,remaining_quantity,daily_dose_count,units_per_dose").eq("user_id", userId).limit(100),
    sb.rpc("zad_occasional_items", { p_user: userId }),
    loadRestockJudge(sb, userId, familyId, now),
    loadPaidRows(sb, userId, now),
  ]);
  const failed = user.error ?? list.error ?? pantry.error;
  if (failed) throw failed;
  const me = (user.data ?? {}) as { country?: string | null; currency?: string | null; travel_country?: string | null; travel_since?: string | null; last_lat?: number | null; last_lon?: number | null; last_location_at?: string | null };
  const currency = me.currency ?? "", country = dealCountry(me, now);
  const listed = [...new Set(((list.data ?? []) as Array<{ item_name: string | null }>).map((r) => r.item_name?.trim() ?? "").filter(Boolean))];
  const low = lowStockToAdd(pantry.data ?? [], listed, Array.isArray(occasional.data) ? occasional.data as string[] : [], isDue);
  const names = [...low, ...listed].slice(0, MAX_ITEMS);

  const hours = (now - Date.parse(me.last_location_at ?? "")) / 3_600_000;
  const known = !!me.last_lat && !!me.last_lon && hours >= 0 && hours <= NEARBY_POINT_MAX_AGE_DAYS * 24;
  const [where, saved, pois] = await Promise.all([
    loadWhere(sb, userId, currency, country),
    savedPrices(sb, { country, currency, medicines: [], groceries: names, now }),
    known ? search("nearby_pois", { lat: me.last_lat, lon: me.last_lon, tag: "supermarket", radius_meters: 3000, waiting: true }) : null,
  ]);

  const items = names.map((name): PlanItem => {
    const w = whereToBuy(name, where.rows, where.deals, now, where.homes, where.city), web = saved.get(name);
    const offers = [
      ...w.deals.map((d) => ({ shop: d.store, price: d.price, what: d.item, from: `عرض${d.until ? ` لحد ${d.until}` : ""}` })),
      ...w.stores.flatMap((s) => s.price === null ? [] : [{ shop: s.store, price: s.price, from: "من فواتير عملاء زاد" }]),
      ...(web ? [{ shop: web.shop, price: web.price, from: `من بحث النت يوم ${day(web.at)}` }] : []),
    ].sort((a, b) => a.price - b.price);
    const before = paidBefore(paid, name, 0, currency);
    return { name, best: offers[0] ?? null, paid: before && { price: before.price, at: before.at } };
  });
  // The customer is waiting: three searches at most, and none is waited for beyond ten seconds. What they find is kept for a week.
  await Promise.race([
    new Promise((done) => setTimeout(done, 10_000)),
    Promise.all(items.filter((i) => !i.best).slice(0, 3).map(async (i) => {
      const found = await webPrice(sb, { item: i.name, country, currency: currency || null, now, search: (p) => search("estimate_price", p) }).catch(() => null);
      const host = found && URL.parse(found.sources?.[0]?.url ?? "")?.hostname.replace(/^www\./, "");
      if (found && host && found.currency === currency) i.best = { shop: found.store ?? `موقع ${host}`, price: found.high, from: "من بحث النت دلوقتي" };
    })),
  ]);
  const near = ((pois as { stores?: NearShop[] } | null)?.stores ?? []).filter((s) => s?.name && Number.isFinite(s.distance_meters));
  return {
    medicines: ((meds.data ?? []) as Array<MedicineRow & { name: string }>).filter(medicineLow).map((m) => m.name.trim()).slice(0, 5),
    low: items.slice(0, low.length), listed: items.slice(low.length), more: [...low, ...listed].slice(MAX_ITEMS),
    currency, near: near.sort((a, b) => a.distance_meters - b.distance_meters), pointHours: known ? hours : null,
  };
}
