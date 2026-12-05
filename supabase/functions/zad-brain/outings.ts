// outings.ts — عروض السينما وترشيح الخروجات والمطاعم والسفر (البندين ٢٠ و٢١). جوه find_deals، من غير أداة جديدة.
//
// مفيش مصدر رسمي لعروض السينما: نتايج بحث حقيقية بلينكها ومصدرها بس. الترشيح من صرف الحساب نفسه وبلده الفعلي
// (travel_country وإلا country). وضع الأطفال: find_deals مقفول من الأساس (validators.ts).

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { commissionUrl } from "../_shared/commissionLinks.ts";
import { pickAuthor } from "./chatShop.ts";
import { countryNameAr, itemKey } from "./shared.ts";
import { customerCity, dealCountry, favoriteStores } from "./tasteDeals.ts";

export type OutingKind = "cinema" | "restaurant" | "outing" | "travel";

// أول الكلام بس: «شنطة سفر» منتج مش سفرية.
const KINDS: Array<[OutingKind, RegExp]> = [
  ["cinema", /^(سينما|سينمات|افلام سينما|تذاكر? سينما|cinema|movies?)(\s|$)/],
  ["restaurant", /^(مطعم|مطاعم|اكل بره|اكل برا|كافيه|كافيهات|restaurants?)(\s|$)/],
  ["travel", /^(سفر|سفريه|سفريات|رحله|رحلات|مصيف|فندق|فنادق|travel|hotels?)(\s|$)/],
  ["outing", /^(خروجه|خروجات|خروج|فسحه|فسح|تمشيه|outings?)(\s|$)/],
];

/** نوع الخروجة من الصنف المطلوب، أو null. محل بعينه = عروضه العادية. نقي. */
export function outingKind(store: string, item: string): OutingKind | null {
  if (store.trim()) return null;
  const want = itemKey(item).replace(/^(عروض|عرض)\s+/, "").replace(/(^|\s)ال/g, "$1");
  return KINDS.find(([, re]) => re.test(want))?.[0] ?? null;
}

export interface SpendRow {
  amount: number | string | null;
  currency: string | null;
  category: string | null;
  merchant_name: string | null;
}

const OUTING_CATEGORIES = new Set(["المطاعم", "الترفيه"]);

/** صرفه على المطاعم والترفيه: أماكنه المتكررة ووسيط المرة بكل عملة. null = مفيش سجل. نقي. */
export function outingHabit(rows: readonly SpendRow[]): string | null {
  const mine = rows.filter((r) => OUTING_CATEGORIES.has(String(r.category ?? "")) && Math.abs(Number(r.amount)) > 0);
  if (!mine.length) return null;
  const byCurrency = new Map<string, number[]>();
  for (const r of mine) {
    const c = String(r.currency ?? "").trim();
    byCurrency.set(c, [...(byCurrency.get(c) ?? []), Math.abs(Number(r.amount))]);
  }
  const typical = [...byCurrency].map(([c, list]) => {
    const s = [...list].sort((a, b) => a - b);
    return `${Math.round(s[Math.floor(s.length / 2)])} ${c}`.trim();
  });
  const places = favoriteStores(mine).slice(0, 3);
  return `من صرفه هو آخر ٩٠ يوم على المطاعم والترفيه: ${mine.length} مرة، المرة غالباً حوالي ${typical.join(" / ")}` +
    (places.length ? `، وأكتر أماكنه: ${places.join("، ")}` : "") + ".";
}

/** البحث نفسه: كلمة بالعربي وبالإنجليزي، ببلده ومدينته. نقي. */
export function outingQuery(kind: OutingKind, country: string, city: string): { query: string; query_en: string; country: string } {
  const place = [city, countryNameAr(country)].filter(Boolean).join(" ");
  const [ar, en] = {
    cinema: ["عروض تذاكر السينما", "cinema ticket offers"],
    restaurant: ["مطاعم مرشحة وعروضها", "best restaurants and offers"],
    outing: ["أماكن خروج وفسح", "things to do"],
    travel: ["رحلات وعروض سفر داخلية", "domestic trip and hotel offers"],
  }[kind];
  return { query: `${ar} ${place}`.trim(), query_en: `${en} ${city} ${country}`.replace(/\s+/g, " ").trim(), country };
}

export interface SearchHit {
  title: string;
  url: string;
  snippet: string;
}

export interface OutingPick {
  title: string;
  store: string | null;
  source_url: string;
}

const NEARBY_TAG: Record<OutingKind, string | null> = { cinema: "cinema", restaurant: "restaurant", outing: "park", travel: null };

/** نص الأداة للموديل. لينك التسوق بيعدّي على commissionLinks (SHEIN من غير عمولة بيتشال). نقي. */
export function describeOutings(
  kind: OutingKind, country: string, habit: string | null, hits: readonly SearchHit[], picks: readonly OutingPick[] = [],
): string {
  const results = hits
    .map((h) => ({ ...h, url: /^https:\/\//.test(h.url) ? commissionUrl(h.url, { country, term: h.title }) : null }))
    .filter((h) => h.url)
    .slice(0, 4);
  const what = { cinema: "السينما", restaurant: "المطاعم", outing: "الخروجات", travel: "السفر" }[kind];
  const tag = NEARBY_TAG[kind];
  return [
    `طلب ${what} في ${countryNameAr(country) || country}.`,
    ...(habit ? [habit] : []),
    ...(picks.length
      ? ["ترشيحات سوشيال حديثة:", ...picks.map((p) => {
        const author = pickAuthor(p.source_url, p.store);
        return `- ${p.title}${author ? ` (${author})` : ""} — ${p.source_url}`;
      })]
      : []),
    ...(results.length
      ? ["نتايج بحث حقيقية (العنوان ولينك المصدر):", ...results.map((h) => `- ${h.title} — ${h.url}\n  ${h.snippet.slice(0, 160)}`)]
      : ["البحث مارجّعش نتايج دلوقتي — قول كده بصراحة."]),
    "اعرض من اللي فوق بس بلينكه ومصدره. ممنوع تألّف عرض أو سعر أو ميعاد أو اسم مكان؛ السعر يتقال لو مكتوب في النتيجة بس، ومعاه «اتأكد من المصدر».",
    ...(tag ? [`لو عايز الأقرب ليه: find_nearby_stores (tag=${tag}).`] : []),
  ].join("\n");
}

export async function findOutings(
  sb: SupabaseClient,
  userId: string,
  kind: OutingKind,
  search: (payload: Record<string, unknown>) => Promise<unknown>,
  now = Date.now(),
): Promise<string> {
  const { data: me } = await sb.from("zad_users").select("country,travel_country,travel_since").eq("id", userId).maybeSingle();
  const country = dealCountry(me as { country?: string | null; travel_country?: string | null; travel_since?: string | null } | null, now);
  if (!/^[A-Z]{2}$/.test(country)) return "بلد العميل مش معروف — اسأله هو في أنهي بلد.";
  const [city, { data: spend }, { data: picks }] = await Promise.all([
    customerCity(sb, userId, country).catch(() => ""),
    sb.from("zad_transactions").select("amount,currency,category,merchant_name").eq("user_id", userId).eq("txn_kind", "expense")
      .gte("created_at", new Date(now - 90 * 86_400_000).toISOString()).limit(500).then((r) => r, () => ({ data: null })),
    kind === "restaurant" || kind === "outing"
      ? sb.from("zad_social_picks").select("title,store,source_url").eq("country", country).eq("kind", "restaurant")
        .gt("expires_at", new Date(now).toISOString()).order("found_at", { ascending: false }).limit(3).then((r) => r, () => ({ data: null }))
      : Promise.resolve({ data: null }),
  ]);
  const res = await search(outingQuery(kind, country, city)).catch(() => null) as { results?: SearchHit[] } | null;
  return describeOutings(kind, country, outingHabit((spend ?? []) as SpendRow[]), res?.results ?? [], (picks ?? []) as OutingPick[]);
}
