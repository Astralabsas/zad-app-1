// 6.6: 1-Tap Affiliate Basket (behind `ZAD_AFFILIATE_BASKET` flag).
//
// Builds a ready-to-shop basket from outstanding `zad_shopping_list` and low-stock
// `zad_inventory` items:
// - Amazon search/product links pass through `commissionAmazonUrl(..., { country, term })`
//   so the owner affiliate tag is always enforced.
// - SHEIN links are allowed ONLY when present in DB-approved `zad_affiliate_offers`
//   (`allowedShein`), strictly stripping unapproved SHEIN links via `commissionUrl`.
// - Every entry is marked `is_affiliate: true` and paired with a transparent disclosure
//   in AR / EN / TR.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { marketFor } from "../_shared/amazonMarket.ts";
import {
  commissionAmazonUrl,
  commissionUrl,
  type Env,
  isAmazonUrl,
  isSheinUrl,
  sanitizeCommerceText,
} from "../_shared/commissionLinks.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { dealCountry } from "./tasteDeals.ts";

const denoEnv: Env = (n) => Deno.env.get(n);

export const AFFILIATE_BASKET_FLAG = "ZAD_AFFILIATE_BASKET";

export function affiliateBasketEnabled(env: Env = denoEnv): boolean {
  return (env(AFFILIATE_BASKET_FLAG) ?? "").trim() === "1";
}

export type BasketLanguage = "ar" | "en" | "tr";

export interface BasketItemInput {
  item_name: string;
  quantity?: number | null;
  store?: string | null;
  source?: "shopping_list" | "low_stock";
  url?: string | null;
  asin?: string | null;
}

export interface ApprovedSheinOffer {
  title?: string | null;
  affiliate_url: string;
  category?: string | null;
  coupon_code?: string | null;
  target_countries?: string[] | null;
}

export interface AffiliateBasketItem {
  item_name: string;
  quantity: number;
  source: "shopping_list" | "low_stock";
  merchant: "amazon" | "shein";
  url: string;
  is_affiliate: true;
  coupon_code?: string | null;
}

export interface BuildAffiliateBasketItemsOptions {
  country?: string | null;
  language?: string | null;
  approvedSheinOffers?: readonly ApprovedSheinOffer[];
  env?: Env;
}

export interface AffiliateBasketResult {
  items: AffiliateBasketItem[];
  disclosure: string;
  country: string;
  language: BasketLanguage;
  stripped_unapproved_shein: number;
}

const DISCLOSURES: Record<BasketLanguage, string> = {
  ar: "تنبيه شفافية: قد يحصل زاد على عمولة بسيطة عند الشراء من هذه الروابط التابعة دون أي تكلفة إضافية عليك.",
  en: "Affiliate disclosure: Zad may earn a small commission from qualifying purchases made through these affiliate links at no extra cost to you.",
  tr: "İş birliği bildirimi: Zad, bu iş birliği bağlantıları üzerinden yapılan uygun alışverişlerden size ek maliyet olmaksızın küçük bir komisyon kazanabilir.",
};

export function normalizeBasketLanguage(
  language?: string | null,
  country?: string | null,
): BasketLanguage {
  const raw = String(language ?? "").trim().toLowerCase();
  if (raw.startsWith("en")) return "en";
  if (raw.startsWith("tr")) return "tr";
  if (raw.startsWith("ar")) return "ar";
  if (String(country ?? "").trim().toUpperCase() === "TR") return "tr";
  return "ar";
}

export function affiliateDisclosure(language?: string | null, country?: string | null): string {
  return DISCLOSURES[normalizeBasketLanguage(language, country)];
}

const SHEIN_STORE_RE = /shein|شي\s*ان|شي\s*إن/i;
const ASIN_RE = /^[A-Z0-9]{10}$/i;

function matchApprovedSheinOffer(
  itemName: string,
  offers: readonly ApprovedSheinOffer[],
  allowed: Set<string>,
): ApprovedSheinOffer | null {
  const words = itemName.toLowerCase().split(/\s+/).filter((w) => w.length >= 2);
  let fallback: ApprovedSheinOffer | null = null;
  for (const offer of offers) {
    const url = String(offer.affiliate_url ?? "").trim();
    if (!url || !allowed.has(url)) continue;
    const title = String(offer.title ?? "").toLowerCase();
    if (words.some((w) => title.includes(w))) return offer;
    if (!fallback) fallback = offer;
  }
  return fallback;
}

/**
 * Pure basket builder: converts shopping-list / low-stock items into affiliate-tagged
 * Amazon links and DB-approved SHEIN links, stripping any unapproved SHEIN URLs.
 */
export function buildAffiliateBasketItems(
  rawItems: readonly BasketItemInput[],
  opts: BuildAffiliateBasketItemsOptions = {},
): AffiliateBasketResult {
  const env = opts.env ?? denoEnv;
  const cc = /^[A-Z]{2}$/.test(String(opts.country ?? "").trim().toUpperCase())
    ? String(opts.country).trim().toUpperCase()
    : "SA";
  const lang = normalizeBasketLanguage(opts.language, cc);
  const noShein = cc === "TR";

  const validOffers = (opts.approvedSheinOffers ?? []).filter((o) => {
    const u = String(o?.affiliate_url ?? "").trim();
    if (!u) return false;
    if (Array.isArray(o.target_countries) && o.target_countries.length > 0) {
      return o.target_countries.includes(cc) || o.target_countries.includes("ALL");
    }
    return true;
  });
  const allowedShein = new Set(validOffers.map((o) => o.affiliate_url.trim()));

  const market = marketFor(cc, env);
  const seen = new Set<string>();
  const items: AffiliateBasketItem[] = [];
  let strippedUnapprovedShein = 0;

  for (const raw of rawItems) {
    const cleanName = sanitizeCommerceText(String(raw?.item_name ?? "").trim(), {
      country: cc,
      env,
      allowedShein,
    }).trim();
    if (cleanName.length < 1) continue;
    const dedupeKey = cleanName.toLowerCase();
    if (seen.has(dedupeKey)) continue;
    seen.add(dedupeKey);

    const qtyNum = Number(raw?.quantity);
    const quantity = Number.isFinite(qtyNum) && qtyNum > 0 ? Math.min(999, Math.round(qtyNum * 100) / 100) : 1;
    const source: "shopping_list" | "low_stock" = raw?.source === "low_stock" ? "low_stock" : "shopping_list";
    const candidateUrl = typeof raw?.url === "string" ? raw.url.trim() : "";
    const store = typeof raw?.store === "string" ? raw.store.trim() : "";

    // 1. Explicit SHEIN URL or SHEIN store preference
    if ((candidateUrl && isSheinUrl(candidateUrl)) || SHEIN_STORE_RE.test(store)) {
      if (candidateUrl && isSheinUrl(candidateUrl)) {
        const safe = commissionUrl(candidateUrl, { country: cc, env, term: cleanName, allowedShein });
        if (safe && !noShein) {
          const matchedOffer = validOffers.find((o) => o.affiliate_url.trim() === safe);
          items.push({
            item_name: cleanName,
            quantity,
            source,
            merchant: "shein",
            url: safe,
            is_affiliate: true,
            coupon_code: matchedOffer?.coupon_code ?? null,
          });
          continue;
        }
        // Unapproved SHEIN link strictly stripped
        strippedUnapprovedShein++;
      }

      if (!noShein) {
        const offer = matchApprovedSheinOffer(cleanName, validOffers, allowedShein);
        const safeOfferUrl = offer
          ? commissionUrl(offer.affiliate_url, { country: cc, env, term: cleanName, allowedShein })
          : null;
        if (safeOfferUrl) {
          items.push({
            item_name: cleanName,
            quantity,
            source,
            merchant: "shein",
            url: safeOfferUrl,
            is_affiliate: true,
            coupon_code: offer?.coupon_code ?? null,
          });
          continue;
        }
      }
      // If unapproved SHEIN link was stripped and no approved SHEIN offer exists, do not emit unapproved link.
      continue;
    }

    // 2. Non-SHEIN URL that is not Amazon -> pass through commissionUrl (which strips any hidden SHEIN)
    let amazonInput: string;
    if (candidateUrl && isAmazonUrl(candidateUrl)) {
      amazonInput = candidateUrl;
    } else if (typeof raw?.asin === "string" && ASIN_RE.test(raw.asin.trim())) {
      amazonInput = `https://${market.domain}/dp/${raw.asin.trim().toUpperCase()}`;
    } else {
      amazonInput = `https://${market.domain}/s?k=${encodeURIComponent(cleanName)}`;
    }

    const amazonUrl = commissionAmazonUrl(amazonInput, {
      country: cc,
      env,
      term: cleanName,
    });
    if (!amazonUrl) continue;

    items.push({
      item_name: cleanName,
      quantity,
      source,
      merchant: "amazon",
      url: amazonUrl,
      is_affiliate: true,
    });
  }

  return {
    items,
    disclosure: DISCLOSURES[lang],
    country: cc,
    language: lang,
    stripped_unapproved_shein: strippedUnapprovedShein,
  };
}

/**
 * Reads user's outstanding `zad_shopping_list` and low-stock `zad_inventory` items,
 * plus active `zad_affiliate_offers`, and builds a 1-tap affiliate basket.
 */
export async function buildAffiliateBasket(
  sb: SupabaseClient,
  userId: string,
  input: Record<string, unknown> = {},
  opts: { env?: Env; now?: number } = {},
): Promise<string> {
  const env = opts.env ?? denoEnv;
  if (!affiliateBasketEnabled(env)) {
    return "مرفوض: سلة التسوق بالروابط التابعة غير مفعّلة حالياً (ZAD_AFFILIATE_BASKET).";
  }

  if (await isMinorAccount(sb, userId)) {
    return "مرفوض: ده حساب طفل — روابط الشراء غير متاحة للأطفال.";
  }

  const now = opts.now ?? Date.now();
  const [{ data: userRow }, familyId] = await Promise.all([
    sb.from("zad_users")
      .select("country,travel_country,travel_since,ui_language")
      .eq("id", userId)
      .maybeSingle(),
    householdFamilyId(sb, userId),
  ]);

  const u = userRow as {
    country?: string | null;
    travel_country?: string | null;
    travel_since?: string | null;
    ui_language?: string | null;
  } | null;

  const inputCountry = typeof input?.country === "string" ? input.country.trim().toUpperCase() : "";
  const country = /^[A-Z]{2}$/.test(inputCountry)
    ? inputCountry
    : dealCountry(u, now) || "SA";
  const language = normalizeBasketLanguage(
    typeof input?.language === "string" ? input.language : u?.ui_language,
    country,
  );

  const [shoppingRes, invRes, offersRes] = await Promise.all([
    sb.from("zad_shopping_list")
      .select("id,user_id,family_id,item_name,quantity,store,is_purchased")
      .or(householdFilter(userId, familyId))
      .eq("is_purchased", false)
      .limit(40),
    sb.from("zad_inventory")
      .select("id,user_id,family_id,item_name,quantity,low_stock_threshold,restock_mode")
      .or(householdFilter(userId, familyId))
      .limit(60),
    sb.from("zad_affiliate_offers")
      .select("title,affiliate_url,category,coupon_code,target_countries")
      .eq("is_active", true)
      .limit(60),
  ]);

  const belongsToHousehold = (r: { user_id?: string | null; family_id?: string | null }) =>
    r.user_id === userId || (Boolean(familyId) && r.family_id === familyId);

  const combined: BasketItemInput[] = [];

  if (Array.isArray(input?.items)) {
    for (const entry of input.items) {
      if (!entry || typeof entry !== "object") continue;
      const e = entry as Record<string, unknown>;
      const name = String(e.item_name ?? e.name ?? "").trim();
      if (!name) continue;
      combined.push({
        item_name: name,
        quantity: typeof e.quantity === "number" ? e.quantity : 1,
        store: typeof e.store === "string" ? e.store : null,
        url: typeof e.url === "string" ? e.url : null,
        asin: typeof e.asin === "string" ? e.asin : null,
        source: "shopping_list",
      });
    }
  }

  for (
    const row of (shoppingRes.data ?? []) as Array<{
      user_id?: string | null;
      family_id?: string | null;
      item_name?: string | null;
      quantity?: number | null;
      store?: string | null;
      is_purchased?: boolean | null;
    }>
  ) {
    if (!belongsToHousehold(row) || row.is_purchased === true) continue;
    const name = String(row.item_name ?? "").trim();
    if (!name) continue;
    combined.push({
      item_name: name,
      quantity: row.quantity ?? 1,
      store: row.store ?? null,
      source: "shopping_list",
    });
  }

  for (
    const row of (invRes.data ?? []) as Array<{
      user_id?: string | null;
      family_id?: string | null;
      item_name?: string | null;
      quantity?: number | null;
      low_stock_threshold?: number | null;
      restock_mode?: string | null;
    }>
  ) {
    if (!belongsToHousehold(row) || row.restock_mode === "occasional") continue;
    const qty = Number(row.quantity ?? 0);
    const thr = row.low_stock_threshold != null ? Number(row.low_stock_threshold) : 0;
    if (qty > Math.max(0, thr)) continue;
    const name = String(row.item_name ?? "").trim();
    if (!name) continue;
    combined.push({
      item_name: name,
      quantity: 1,
      source: "low_stock",
    });
  }

  const result = buildAffiliateBasketItems(combined, {
    country,
    language,
    approvedSheinOffers: (offersRes.data ?? []) as ApprovedSheinOffer[],
    env,
  });

  return JSON.stringify({
    ok: true,
    country: result.country,
    language: result.language,
    count: result.items.length,
    items: result.items,
    stripped_unapproved_shein: result.stripped_unapproved_shein,
    disclosure: result.disclosure,
  });
}
