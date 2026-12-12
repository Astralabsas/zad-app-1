// الاحتياج من المخزون + «فاضل كام يوم» (zad_pantry_runout_for) + قايمة التسوق، ومطابقته بكتالوج الأفلييت (affiliate_products).
// اتنقل من amazon-creators-search/recommendations.ts (١٣/١١، ZAD_PLAN ١٠.٤) عشان بوت تليجرام يرشّح نفس
// الترشيحات اللي في شريط أمازون في الرئيسية، من غير نسخة تانية من القواعد.

export interface InventoryRow { item_name: string; quantity: number | null; low_stock_threshold: number | null; unit?: string | null }
export interface ShoppingRow { item_name: string; is_purchased: boolean | null }
export interface CatalogRow {
  id: string; product_name_ar: string; product_name_search_keywords: string[] | null;
  asin: string | null; asin_verified: boolean | null; image_url: string | null; average_price_sar: number | null; is_active: boolean | null;
}

import { type Runout, type RunoutRow, runoutOf } from "./pantryRunout.ts";
import { type Affinity, dealRelevance } from "./dealRelevance.ts";

/** السبب كمفتاح، عشان التطبيق يكتبه بلغة العميل. */
export type NeedKind = "out" | "soon" | "low" | "list" | "regular";
export interface Need { name: string; reason: string; score: number; days_left: number | null; kind?: NeedKind }


export function normalizeAr(raw: string): string {
  return raw.trim().toLowerCase()
    .replace(/[ً-ْـ]/g, "")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .replace(/\s+/g, " ");
}


/** الاحتياج الحقيقي: خلص (٤) > هيخلص خلال ٣ أيام حسب استهلاكه (٤) > قليل (٣) > في قايمة التسوق (٢) > بيستهلكه باستمرار وقرّب (١). */
/**
 * [days] = «فاضل كام يوم» بتاع التطبيق بالاسم بعد normalizeAr (amazonDays). فاضية (القراية فشلت) = الاحتياج من
 * الكمية والقايمة بس، من غير أي «هيخلص».
 * [affinities] = اللي العميل قاله أو عمله (dealRelevance.ts): «مش باكل X» بيمنع ترشيح X من المخزن (قايمة التسوق هو
 * اللي كاتبها فمابتتلمسش)، واللي بيحبه بيتقدّم على اللي زيه في الأهمية.
 */
export function computeNeeds(
  inv: InventoryRow[], shopping: ShoppingRow[], limit = 10, days?: ReadonlyMap<string, Runout>,
  affinities: readonly Affinity[] = [],
): Need[] {
  const needs = new Map<string, Need>();
  const consider = (name: string, score: number, kind: NeedKind, reason: string, daysLeft: number | null = null) => {
    const key = normalizeAr(name);
    if (!key) return;
    const prev = needs.get(key);
    if (!prev || score > prev.score) needs.set(key, { name: name.trim(), reason, score, days_left: daysLeft, kind });
  };
  for (const item of inv) {
    if (dealRelevance({ item: item.item_name }, affinities).blocked) continue;
    const qty = Number(item.quantity ?? 0);
    const known = days?.get(normalizeAr(item.item_name));
    const daysLeft = known?.daysLeft ?? null;
    const basis = known?.confidence === "prior"
      ? "على قد أفراد البيت"
      : known?.confidence === "opened"
      ? "عشان مفتوح"
      : "حسب استهلاكك";
    if (qty <= 0) consider(item.item_name, 4, "out", "خلص من مخزونك", 0);
    else if (daysLeft !== null && daysLeft <= 3) consider(item.item_name, 4, "soon", `هيخلص خلال ${Math.max(1, Math.ceil(daysLeft))} يوم ${basis}`, daysLeft);
    else if (qty <= Number(item.low_stock_threshold ?? 2)) consider(item.item_name, 3, "low", "قارب على النفاد", daysLeft);
    else if (daysLeft !== null && daysLeft <= 10) consider(item.item_name, 1, "regular", "بتستهلكه باستمرار", daysLeft);
  }
  for (const s of shopping) if (!s.is_purchased) consider(s.item_name, 2, "list", "في قايمة التسوق");
  const liking = (n: Need) => Math.max(0, dealRelevance({ item: n.name }, affinities).score);
  return [...needs.values()]
    .sort((a, b) => b.score - a.score || liking(b) - liking(a) || (a.days_left ?? 99) - (b.days_left ?? 99))
    .slice(0, limit);
}

/**
 * للكارت اللي التطبيق بيبنيه من مخزنه المحلي: [avoid] أصناف المخزن اللي قال إنه مش عايزها (ومش كاتبها في القايمة)،
 * و[liked] اللي بيحبه من المخزن والقايمة. أسماء أصنافه هو بس، من غير سبب التفضيل.
 */
export function tasteHints(
  inv: InventoryRow[], shopping: ShoppingRow[], affinities: readonly Affinity[],
): { avoid: string[]; liked: string[] } {
  const listed = new Set(shopping.filter((s) => !s.is_purchased).map((s) => normalizeAr(s.item_name)));
  const names = [...new Set([...inv, ...shopping].map((r) => r.item_name.trim()))].filter(Boolean);
  const judged = names.map((name) => ({ name, ...dealRelevance({ item: name }, affinities) }));
  return {
    avoid: judged.filter((j) => j.blocked && !listed.has(normalizeAr(j.name))).map((j) => j.name),
    liked: judged.filter((j) => !j.blocked && j.score > 0).map((j) => j.name),
  };
}

/** صف كتالوج متحقق منه بيدّي صورة وسعر ولينك منتج مباشر؛ غير كده بحث بالتاج (مستحيل يرجّع 404). */
export function matchCatalog(need: Need, catalog: CatalogRow[]): CatalogRow | null {
  const key = normalizeAr(need.name);
  let best: CatalogRow | null = null;
  let bestScore = 0;
  for (const p of catalog) {
    if (!p.is_active) continue;
    const hay = [p.product_name_ar, ...(p.product_name_search_keywords ?? [])].map(normalizeAr).filter(Boolean);
    const score = hay.some((h) => h === key) ? 2 : hay.some((h) => h.length >= 2 && (h.includes(key) || key.includes(h))) ? 1 : 0;
    if (score > bestScore) { bestScore = score; best = p; }
  }
  return best;
}

/** The URL when Amazon itself serves it (a product photo), else null — never a stock picture. */
export function amazonImageOrNull(url: unknown): string | null {
  if (typeof url !== "string") return null;
  let u: URL;
  try { u = new URL(url.trim()); } catch { return null; }
  if (u.protocol !== "https:") return null;
  const host = u.hostname.toLowerCase();
  const hosts = ["m.media-amazon.com", "images-na.ssl-images-amazon.com", "images-eu.ssl-images-amazon.com",
    "images-fe.ssl-images-amazon.com", "images-amazon.com", "ssl-images-amazon.com"];
  return hosts.some((h) => host === h || host.endsWith(`.${h}`)) ? u.toString() : null;
}

/**
 * صفوف zad_pantry_runout_for ⇒ خريطة بالاسم بعد normalizeAr لـcomputeNeeds (اسم متكرر = الأقرب يخلص).
 * [priorRows] (zad_pantry_prior_days_for) لـ«لسه» بس: صنف بالمعدل المبدئي اتقال عليه «لسه» مايترشحش بالأيام.
 */
export function amazonDays(runoutRows: unknown, priorRows?: unknown): Map<string, Runout> {
  const held = new Set(
    (Array.isArray(priorRows) ? priorRows as Array<{ item_name?: unknown; held?: unknown } | null> : [])
      .filter((r) => r?.held === true).map((r) => normalizeAr(String(r!.item_name))),
  );
  const out = new Map<string, Runout>();
  for (const r of Array.isArray(runoutRows) ? runoutRows as RunoutRow[] : []) {
    const v = runoutOf(r);
    if (!v) continue;
    const key = normalizeAr(r.item_name);
    if (v.confidence === "prior" && held.has(key)) continue;
    const prev = out.get(key);
    if (!prev || v.daysLeft < prev.daysLeft) out.set(key, v);
  }
  return out;
}
