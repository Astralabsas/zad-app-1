// 7.1: Legal Saudi Deals Aggregator Connector (behind `ZAD_DEALS_AGGREGATOR`, default OFF).
//
// Strictly allowlists 3 legal Saudi partner feeds (official retailer JSON/RSS & official
// affiliate partner feeds ONLY — zero HTML scraping, zero arbitrary URLs):
//   1. `panda_sa`            — Panda Retail official JSON/RSS feed
//   2. `danube_sa`           — Danube / BinDawood official JSON/RSS feed
//   3. `amazon_sa_affiliate` — Amazon.sa official affiliate partner feed (owner tag enforced)
//
// Matches active deals against family shopping list items, computes exact SAR savings
// (using integer halala arithmetic), and attaches explicit affiliate/source attribution to
// every external link.

import { marketFor } from "./amazonMarket.ts";
import {
  commissionAmazonUrl,
  type Env,
  isAmazonUrl,
  isSheinUrl,
} from "./commissionLinks.ts";
import { normalizeTerm } from "./dealRelevance.ts";

const SA_AMAZON_HOST = marketFor("SA", () => undefined).domain;
const SA_AMAZON_APEX = SA_AMAZON_HOST.replace(/^www\./, "");

const denoEnv: Env = (n) => Deno.env.get(n);

export const DEALS_AGGREGATOR_FLAG = "ZAD_DEALS_AGGREGATOR";

/** Flag is OFF by default; enabled only when explicitly set to "1" or "true". */
export function dealsAggregatorEnabled(env: Env = denoEnv): boolean {
  const raw = (env(DEALS_AGGREGATOR_FLAG) ?? "").trim().toLowerCase();
  return raw === "1" || raw === "true";
}

export type SaudiDealSourceId = "panda_sa" | "danube_sa" | "amazon_sa_affiliate";
export type DealFeedFormat = "official_json" | "official_rss" | "affiliate_partner";

export interface LegalDealSourceSpec {
  id: SaudiDealSourceId;
  name: string;
  nameAr: string;
  country: "SA";
  currency: "SAR";
  feedFormat: DealFeedFormat;
  isAffiliate: boolean;
  allowedFeedHosts: readonly string[];
  allowedLinkHosts: readonly string[];
}

/** Frozen registry of the 3 legal Saudi deal sources. */
export const SAUDI_LEGAL_DEAL_SOURCES: Readonly<Record<SaudiDealSourceId, LegalDealSourceSpec>> =
  Object.freeze({
    panda_sa: Object.freeze({
      id: "panda_sa",
      name: "Panda Retail",
      nameAr: "بنده",
      country: "SA",
      currency: "SAR",
      feedFormat: "official_json",
      isAffiliate: false,
      allowedFeedHosts: Object.freeze(["feeds.panda.com.sa", "api.panda.com.sa"]),
      allowedLinkHosts: Object.freeze(["panda.com.sa", "www.panda.com.sa", "shop.panda.com.sa"]),
    }),
    danube_sa: Object.freeze({
      id: "danube_sa",
      name: "Danube",
      nameAr: "الدانوب",
      country: "SA",
      currency: "SAR",
      feedFormat: "official_rss",
      isAffiliate: false,
      allowedFeedHosts: Object.freeze(["feeds.danube.sa", "api.danube.sa"]),
      allowedLinkHosts: Object.freeze(["danube.sa", "www.danube.sa"]),
    }),
    amazon_sa_affiliate: Object.freeze({
      id: "amazon_sa_affiliate",
      name: "Amazon SA",
      nameAr: "أمازون السعودية",
      country: "SA",
      currency: "SAR",
      feedFormat: "affiliate_partner",
      isAffiliate: true,
      allowedFeedHosts: Object.freeze([`webservices.${SA_AMAZON_APEX}`, `feeds.${SA_AMAZON_APEX}`]),
      allowedLinkHosts: Object.freeze([SA_AMAZON_APEX, SA_AMAZON_HOST]),
    }),
  });

export const SAUDI_LEGAL_DEAL_SOURCE_IDS: readonly SaudiDealSourceId[] = Object.freeze([
  "panda_sa",
  "danube_sa",
  "amazon_sa_affiliate",
]);

const DISALLOWED_SCRAPER_HOST_RE =
  /(?:^|\.)(apify\.com|scraperapi\.com|brightdata\.com|scrapingbee\.com|oxylabs\.io|zyte\.com|rapidapi\.com|localhost|127\.0\.0\.1|0\.0\.0\.0)$/i;
const IPV4_RE = /^\d{1,3}(?:\.\d{1,3}){3}$/;

export interface UrlValidationResult {
  valid: boolean;
  url: string | null;
  reason?: string;
}

/**
 * Hard domain allowlist validator for legal feed endpoints and partner product links.
 * Rejects non-HTTPS, credentials, custom ports, IPs, path traversal, scrapers, and any
 * host not explicitly listed in the 3 legal Saudi source specs.
 */
export function validateLegalDealUrl(
  rawUrl: unknown,
  sourceId: SaudiDealSourceId,
  kind: "feed" | "link",
): UrlValidationResult {
  if (typeof rawUrl !== "string") return { valid: false, url: null, reason: "invalid_type" };
  const trimmed = rawUrl.trim();
  if (!trimmed || trimmed.length > 1024 || /\s/.test(trimmed)) {
    return { valid: false, url: null, reason: "malformed_url" };
  }

  if (/(?:^|[\\/])\.\.(?:[\\/?#]|$)|%2e%2e/i.test(trimmed)) {
    return { valid: false, url: null, reason: "path_traversal" };
  }

  let parsed: URL;
  try {
    parsed = new URL(trimmed);
  } catch {
    return { valid: false, url: null, reason: "parse_error" };
  }

  if (parsed.protocol !== "https:") {
    return { valid: false, url: null, reason: "https_required" };
  }
  if (parsed.username || parsed.password || parsed.port) {
    return { valid: false, url: null, reason: "forbidden_url_components" };
  }

  const host = parsed.hostname.toLowerCase();
  if (IPV4_RE.test(host) || host.includes(":") || DISALLOWED_SCRAPER_HOST_RE.test(host)) {
    return { valid: false, url: null, reason: "disallowed_host" };
  }
  if (parsed.pathname.includes("..")) {
    return { valid: false, url: null, reason: "path_traversal" };
  }
  if (isSheinUrl(trimmed)) {
    return { valid: false, url: null, reason: "unapproved_shein_blocked" };
  }

  const spec = SAUDI_LEGAL_DEAL_SOURCES[sourceId];
  if (!spec) {
    return { valid: false, url: null, reason: "unknown_source" };
  }

  const allowlist = kind === "feed" ? spec.allowedFeedHosts : spec.allowedLinkHosts;
  if (!allowlist.includes(host)) {
    return { valid: false, url: null, reason: "host_not_allowlisted" };
  }

  return { valid: true, url: parsed.toString() };
}

// ── Deal Normalization & Parsing (JSON & RSS) ───────────────────────────────

export interface RawFeedDeal {
  id?: string;
  title?: string;
  originalPriceSar?: number;
  dealPriceSar?: number;
  currency?: string;
  url?: string;
  expiresAt?: string | null;
  category?: string | null;
  unitLabel?: string | null;
}

export interface NormalizedDeal {
  id: string;
  sourceId: SaudiDealSourceId;
  sourceName: string;
  sourceNameAr: string;
  feedFormat: DealFeedFormat;
  title: string;
  originalPriceSar: number;
  dealPriceSar: number;
  unitSavingsSar: number;
  discountPct: number;
  currency: "SAR";
  url: string;
  isAffiliate: boolean;
  attributionAr: string;
  attributionEn: string;
  expiresAt: string | null;
  category: string | null;
}

const toHalalas = (sar: number): number => Math.round(sar * 100);
const fromHalalas = (h: number): number => Math.round(h) / 100;

function sanitizeText(raw: unknown, maxLen = 140): string {
  return String(raw ?? "")
    .replace(/<[^>]*>/g, " ")
    .replace(/[\r\n\t]+/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, maxLen);
}

function buildAttribution(spec: LegalDealSourceSpec): { ar: string; en: string } {
  if (spec.isAffiliate) {
    return {
      ar: `رابط شريك (أفلييت) — مصدر رسمي: ${spec.nameAr}`,
      en: `Affiliate link — Official source: ${spec.name}`,
    };
  }
  return {
    ar: `مصدر رسمي: ${spec.nameAr}`,
    en: `Official source: ${spec.name}`,
  };
}

/**
 * Normalizes and validates raw feed deals for a specific allowlisted Saudi source.
 * Drops invalid prices, expired items, non-SAR items, and any URL outside the source allowlist.
 */
export function normalizeLegalDeals(
  sourceId: SaudiDealSourceId,
  rawDeals: readonly RawFeedDeal[],
  opts: { nowMs?: number; env?: Env } = {},
): { deals: NormalizedDeal[]; rejectedCount: number } {
  const spec = SAUDI_LEGAL_DEAL_SOURCES[sourceId];
  const nowMs = opts.nowMs ?? Date.now();
  const env = opts.env ?? denoEnv;
  const attribution = buildAttribution(spec);

  const deals: NormalizedDeal[] = [];
  let rejectedCount = 0;

  for (let i = 0; i < rawDeals.length; i++) {
    const raw = rawDeals[i];
    const title = sanitizeText(raw?.title, 140);
    if (title.length < 2) {
      rejectedCount++;
      continue;
    }

    const currency = String(raw?.currency ?? "SAR").trim().toUpperCase();
    if (currency !== "SAR") {
      rejectedCount++;
      continue;
    }

    const orig = Number(raw?.originalPriceSar);
    const deal = Number(raw?.dealPriceSar);
    if (!Number.isFinite(orig) || !Number.isFinite(deal) || deal <= 0 || orig < deal) {
      rejectedCount++;
      continue;
    }

    if (raw?.expiresAt) {
      const expMs = Date.parse(raw.expiresAt);
      if (Number.isFinite(expMs) && expMs <= nowMs) {
        rejectedCount++;
        continue;
      }
    }

    const validated = validateLegalDealUrl(raw?.url, sourceId, "link");
    if (!validated.valid || !validated.url) {
      rejectedCount++;
      continue;
    }

    let finalUrl = validated.url;
    if (sourceId === "amazon_sa_affiliate" && isAmazonUrl(finalUrl)) {
      const tagged = commissionAmazonUrl(finalUrl, { country: "SA", env, term: title });
      if (!tagged) {
        rejectedCount++;
        continue;
      }
      finalUrl = tagged;
    }

    const origHalalas = toHalalas(orig);
    const dealHalalas = toHalalas(deal);
    const savingsHalalas = Math.max(0, origHalalas - dealHalalas);
    const discountPct = origHalalas > 0
      ? Math.round((savingsHalalas / origHalalas) * 100)
      : 0;

    deals.push({
      id: sanitizeText(raw?.id, 64) || `${sourceId}:${i + 1}`,
      sourceId,
      sourceName: spec.name,
      sourceNameAr: spec.nameAr,
      feedFormat: spec.feedFormat,
      title,
      originalPriceSar: fromHalalas(origHalalas),
      dealPriceSar: fromHalalas(dealHalalas),
      unitSavingsSar: fromHalalas(savingsHalalas),
      discountPct,
      currency: "SAR",
      url: finalUrl,
      isAffiliate: spec.isAffiliate,
      attributionAr: attribution.ar,
      attributionEn: attribution.en,
      expiresAt: raw?.expiresAt ?? null,
      category: raw?.category ? sanitizeText(raw.category, 60) : null,
    });
  }

  return { deals, rejectedCount };
}

function xmlTagValue(block: string, tag: string): string | undefined {
  const re = new RegExp(`<${tag}(?:\\s[^>]*)?>([\\s\\S]*?)<\\/${tag}>`, "i");
  const m = re.exec(block);
  if (!m) return undefined;
  return m[1].replace(/^<!\[CDATA\[([\s\S]*?)\]\]>$/, "$1").trim();
}

/**
 * Parses an official retailer XML/RSS feed (such as Danube RSS) into `RawFeedDeal[]`.
 * Uses lightweight tag extraction with zero HTML scraping or code evaluation.
 */
export function parseOfficialRssFeed(xmlText: string): RawFeedDeal[] {
  if (typeof xmlText !== "string" || !xmlText.includes("<item")) return [];
  const items: RawFeedDeal[] = [];
  const itemRe = /<item\b[^>]*>([\s\S]*?)<\/item>/gi;
  let match: RegExpExecArray | null;
  while ((match = itemRe.exec(xmlText)) !== null) {
    const body = match[1];
    const title = xmlTagValue(body, "title");
    const link = xmlTagValue(body, "link");
    const guid = xmlTagValue(body, "guid");
    const origRaw = xmlTagValue(body, "original_price") ?? xmlTagValue(body, "g:price");
    const dealRaw = xmlTagValue(body, "sale_price") ?? xmlTagValue(body, "g:sale_price");
    const expiresAt = xmlTagValue(body, "expires_at") ?? xmlTagValue(body, "g:expiration_date") ?? null;
    const category = xmlTagValue(body, "category") ?? null;

    const parseSar = (v?: string): number => {
      if (!v) return NaN;
      const num = /([0-9]+(?:\.[0-9]+)?)/.exec(v)?.[1];
      return num ? Number(num) : NaN;
    };

    items.push({
      id: guid,
      title,
      url: link,
      originalPriceSar: parseSar(origRaw),
      dealPriceSar: parseSar(dealRaw),
      currency: "SAR",
      expiresAt,
      category,
    });
  }
  return items;
}

// ── Shopping List Matching & Exact SAR Savings ──────────────────────────────

export interface ShoppingListNeed {
  itemName: string;
  quantity?: number | null;
}

export interface MatchedShoppingDeal {
  itemName: string;
  quantity: number;
  deal: NormalizedDeal;
  totalOriginalSar: number;
  totalDealSar: number;
  totalSavingsSar: number;
}

export interface ShoppingDealsMatchResult {
  enabled: boolean;
  currency: "SAR";
  matches: MatchedShoppingDeal[];
  totalSavingsSar: number;
  totalDealSpendSar: number;
  disclosureAr: string;
  disclosureEn: string;
}

const stemArabic = (w: string): string => normalizeTerm(w).replace(/^ال(?=\S{2})/, "");

function tokenize(text: string): string[] {
  return normalizeTerm(text)
    .split(/[^\p{L}\p{N}]+/u)
    .map(stemArabic)
    .filter((w) => w.length >= 2);
}

function dealMatchesNeed(dealTitle: string, itemName: string): boolean {
  const needTokens = tokenize(itemName);
  if (needTokens.length === 0) return false;
  const dealTokens = tokenize(dealTitle);
  if (dealTokens.length === 0) return false;
  return needTokens.every((nt) =>
    dealTokens.some((dt) => dt === nt || dt.startsWith(nt) || nt.startsWith(dt))
  );
}

const DEALS_DISCLOSURE_AR =
  "عروض من مصادر سعودية رسمية وشركاء معتمدين فقط — قد يحتوي بعضها على روابط تابعة (أفلييت) دون أي تكلفة إضافية عليك.";
const DEALS_DISCLOSURE_EN =
  "Deals come strictly from official Saudi retailer feeds and approved partners — some links are affiliate links at no extra cost to you.";

/**
 * Matches active legal Saudi deals against the family shopping list and computes exact SAR
 * savings using integer halala math. Respects `ZAD_DEALS_AGGREGATOR` (default OFF).
 */
export function matchDealsToShoppingList(
  shoppingList: readonly ShoppingListNeed[],
  deals: readonly NormalizedDeal[],
  opts: { flagEnabled?: boolean; env?: Env } = {},
): ShoppingDealsMatchResult {
  const enabled = opts.flagEnabled !== undefined
    ? Boolean(opts.flagEnabled)
    : dealsAggregatorEnabled(opts.env ?? denoEnv);

  if (!enabled) {
    return {
      enabled: false,
      currency: "SAR",
      matches: [],
      totalSavingsSar: 0,
      totalDealSpendSar: 0,
      disclosureAr: DEALS_DISCLOSURE_AR,
      disclosureEn: DEALS_DISCLOSURE_EN,
    };
  }

  const matches: MatchedShoppingDeal[] = [];
  let totalSavingsHalalas = 0;
  let totalSpendHalalas = 0;

  for (const need of shoppingList) {
    const cleanName = sanitizeText(need?.itemName, 120);
    if (cleanName.length < 2) continue;

    const rawQty = Number(need?.quantity);
    const quantity = Number.isFinite(rawQty) && rawQty > 0
      ? Math.min(999, Math.round(rawQty * 100) / 100)
      : 1;

    const candidates = deals.filter((d) =>
      d.currency === "SAR" &&
      d.unitSavingsSar > 0 &&
      dealMatchesNeed(d.title, cleanName)
    );
    if (candidates.length === 0) continue;

    candidates.sort((a, b) => {
      if (b.unitSavingsSar !== a.unitSavingsSar) return b.unitSavingsSar - a.unitSavingsSar;
      if (a.dealPriceSar !== b.dealPriceSar) return a.dealPriceSar - b.dealPriceSar;
      return a.id.localeCompare(b.id);
    });

    const best = candidates[0];
    const lineOrigHalalas = Math.round(toHalalas(best.originalPriceSar) * quantity);
    const lineDealHalalas = Math.round(toHalalas(best.dealPriceSar) * quantity);
    const lineSavingsHalalas = Math.max(0, lineOrigHalalas - lineDealHalalas);

    totalSavingsHalalas += lineSavingsHalalas;
    totalSpendHalalas += lineDealHalalas;

    matches.push({
      itemName: cleanName,
      quantity,
      deal: best,
      totalOriginalSar: fromHalalas(lineOrigHalalas),
      totalDealSar: fromHalalas(lineDealHalalas),
      totalSavingsSar: fromHalalas(lineSavingsHalalas),
    });
  }

  return {
    enabled: true,
    currency: "SAR",
    matches,
    totalSavingsSar: fromHalalas(totalSavingsHalalas),
    totalDealSpendSar: fromHalalas(totalSpendHalalas),
    disclosureAr: DEALS_DISCLOSURE_AR,
    disclosureEn: DEALS_DISCLOSURE_EN,
  };
}

// ── Legal Feed Fetcher (Allowlist-Gated, Injectable Fetch) ──────────────────

export interface FetchLegalFeedInput {
  sourceId: SaudiDealSourceId;
  feedUrl: string;
  flagEnabled?: boolean;
  env?: Env;
  nowMs?: number;
  fetchFn?: typeof fetch;
}

export interface FetchLegalFeedResult {
  ok: boolean;
  sourceId: SaudiDealSourceId;
  deals: NormalizedDeal[];
  rejectedCount: number;
  error?: string;
}

/**
 * Fetches deals from a strictly allowlisted Saudi partner JSON or RSS feed.
 * Rejects any non-allowlisted URL BEFORE calling `fetch`.
 */
export async function fetchLegalSaudiFeed(input: FetchLegalFeedInput): Promise<FetchLegalFeedResult> {
  const env = input.env ?? denoEnv;
  const enabled = input.flagEnabled !== undefined
    ? Boolean(input.flagEnabled)
    : dealsAggregatorEnabled(env);

  if (!enabled) {
    return { ok: false, sourceId: input.sourceId, deals: [], rejectedCount: 0, error: "flag_disabled" };
  }

  const check = validateLegalDealUrl(input.feedUrl, input.sourceId, "feed");
  if (!check.valid || !check.url) {
    return {
      ok: false,
      sourceId: input.sourceId,
      deals: [],
      rejectedCount: 0,
      error: check.reason ?? "url_rejected",
    };
  }

  const doFetch = input.fetchFn ?? fetch;
  try {
    const resp = await doFetch(check.url, {
      method: "GET",
      headers: { Accept: "application/json, application/rss+xml, application/xml" },
    });
    if (!resp.ok) {
      return {
        ok: false,
        sourceId: input.sourceId,
        deals: [],
        rejectedCount: 0,
        error: `http_${resp.status}`,
      };
    }

    const spec = SAUDI_LEGAL_DEAL_SOURCES[input.sourceId];
    let rawDeals: RawFeedDeal[] = [];
    if (spec.feedFormat === "official_rss") {
      rawDeals = parseOfficialRssFeed(await resp.text());
    } else {
      const json = await resp.json() as { items?: RawFeedDeal[]; deals?: RawFeedDeal[] } | RawFeedDeal[];
      if (Array.isArray(json)) rawDeals = json;
      else if (Array.isArray(json?.items)) rawDeals = json.items;
      else if (Array.isArray(json?.deals)) rawDeals = json.deals;
    }

    const { deals, rejectedCount } = normalizeLegalDeals(input.sourceId, rawDeals, {
      nowMs: input.nowMs,
      env,
    });
    return { ok: true, sourceId: input.sourceId, deals, rejectedCount };
  } catch {
    return { ok: false, sourceId: input.sourceId, deals: [], rejectedCount: 0, error: "fetch_failed" };
  }
}
