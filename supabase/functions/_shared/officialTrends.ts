// 7.2: Official Trends Adapter (behind `ZAD_OFFICIAL_TRENDS`, default OFF).
//
// Strictly supports ONLY official APIs:
//   - YouTube Data API v3 (`https://www.googleapis.com/youtube/v3/...`)
//   - Instagram Graph API (`https://graph.facebook.com/...` / `https://graph.instagram.com/...`)
//
// Explicit Policy Invariants:
//   1. ZERO scraping: explicitly rejects TikTok endpoints, Meta/Instagram web scraping URLs,
//      and third-party scraper proxies (Apify, RapidAPI, BrightData, ScraperAPI, etc.).
//   2. Graceful degradation: returns an empty list with structured `skippedSources` whenever
//      `YOUTUBE_DATA_API_KEY` or `INSTAGRAM_GRAPH_TOKEN` is absent (never throws, never fetches).
//   3. Zero unredacted secrets/PII: API keys/tokens are NEVER echoed in errors or return payloads.
//   4. Filters & ranks trends relevant to user interests for the "Today" surface.

import { normalizeTerm } from "./dealRelevance.ts";

export type Env = (name: string) => string | undefined;
const denoEnv: Env = (n) => Deno.env.get(n);

export const OFFICIAL_TRENDS_FLAG = "ZAD_OFFICIAL_TRENDS";
export const YOUTUBE_API_KEY_ENV = "YOUTUBE_DATA_API_KEY";
export const INSTAGRAM_GRAPH_TOKEN_ENV = "INSTAGRAM_GRAPH_TOKEN";
export const INSTAGRAM_ACCOUNT_ID_ENV = "INSTAGRAM_BUSINESS_ACCOUNT_ID";

/** Flag is OFF by default; enabled only when explicitly set to "1" or "true". */
export function officialTrendsEnabled(env: Env = denoEnv): boolean {
  const raw = (env(OFFICIAL_TRENDS_FLAG) ?? "").trim().toLowerCase();
  return raw === "1" || raw === "true";
}

export type OfficialTrendProvider = "youtube_data_api_v3" | "instagram_graph_api";

const EXPLICITLY_FORBIDDEN_HOST_RE =
  /(?:^|\.)(tiktok\.com|tiktokv\.com|musical\.ly|snaptik\.[a-z]+|instagram\.com|facebook\.com|fbcdn\.net|threads\.net|apify\.com|rapidapi\.com|brightdata\.com|scraperapi\.com|scrapingbee\.com|oxylabs\.io|zyte\.com)$/i;

const OFFICIAL_INSTAGRAM_GRAPH_HOSTS = new Set([
  "graph.facebook.com",
  "graph.instagram.com",
]);

export interface EndpointCheckResult {
  allowed: boolean;
  provider: OfficialTrendProvider | null;
  reason?: string;
}

/**
 * Strictly validates that an endpoint belongs to official YouTube Data API v3 or
 * official Instagram Graph API, and explicitly blocks TikTok, Meta web scraping, and
 * third-party scrapers.
 */
export function validateOfficialTrendEndpoint(rawUrl: unknown): EndpointCheckResult {
  if (typeof rawUrl !== "string" || !rawUrl.trim()) {
    return { allowed: false, provider: null, reason: "invalid_url" };
  }
  let parsed: URL;
  try {
    parsed = new URL(rawUrl.trim());
  } catch {
    return { allowed: false, provider: null, reason: "parse_error" };
  }

  if (parsed.protocol !== "https:") {
    return { allowed: false, provider: null, reason: "https_required" };
  }
  if (parsed.username || parsed.password || parsed.port) {
    return { allowed: false, provider: null, reason: "forbidden_url_components" };
  }

  const host = parsed.hostname.toLowerCase();
  const path = parsed.pathname;

  // Check official APIs FIRST (note: graph.facebook.com & graph.instagram.com are official Graph API hosts,
  // whereas www.facebook.com / www.instagram.com / tiktok.com are web/scraping hosts and MUST be rejected).
  if (host === "www.googleapis.com" && path.startsWith("/youtube/v3/")) {
    return { allowed: true, provider: "youtube_data_api_v3" };
  }
  if (OFFICIAL_INSTAGRAM_GRAPH_HOSTS.has(host) && /^\/v\d+\.\d+\//.test(path)) {
    return { allowed: true, provider: "instagram_graph_api" };
  }

  if (/(?:^|\.)(tiktok\.com|tiktokv\.com|musical\.ly|snaptik\.[a-z]+)$/i.test(host)) {
    return { allowed: false, provider: null, reason: "tiktok_scraping_forbidden" };
  }
  if (/(?:^|\.)(instagram\.com|facebook\.com|fbcdn\.net|threads\.net)$/i.test(host)) {
    return { allowed: false, provider: null, reason: "meta_scraping_forbidden" };
  }
  if (EXPLICITLY_FORBIDDEN_HOST_RE.test(host)) {
    return { allowed: false, provider: null, reason: "unofficial_scraper_forbidden" };
  }

  return { allowed: false, provider: null, reason: "unofficial_endpoint_rejected" };
}

// ── Normalized Trend Model & Parsers ────────────────────────────────────────

export interface OfficialTrendItem {
  id: string;
  provider: OfficialTrendProvider;
  title: string;
  creator: string | null;
  tags: string[];
  url: string;
  engagementCount: number;
  publishedAt: string;
  regionCode: string | null;
  familySafe: boolean;
}

function cleanText(raw: unknown, maxLen = 160): string {
  return String(raw ?? "")
    .replace(/<[^>]*>/g, " ")
    .replace(/[\r\n\t]+/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, maxLen);
}

const YOUTUBE_ID_RE = /^[A-Za-z0-9_-]{6,20}$/;

/** Parses official YouTube Data API v3 `videos?chart=mostPopular` JSON response. */
export function parseYouTubeVideosResponse(
  payload: unknown,
  regionCode = "SA",
): OfficialTrendItem[] {
  if (!payload || typeof payload !== "object") return [];
  const items = (payload as { items?: unknown[] }).items;
  if (!Array.isArray(items)) return [];

  const out: OfficialTrendItem[] = [];
  for (const raw of items) {
    if (!raw || typeof raw !== "object") continue;
    const r = raw as Record<string, unknown>;
    const id = typeof r.id === "string" ? r.id.trim() : "";
    if (!YOUTUBE_ID_RE.test(id)) continue;

    const snippet = (r.snippet && typeof r.snippet === "object"
      ? r.snippet
      : {}) as Record<string, unknown>;
    const stats = (r.statistics && typeof r.statistics === "object"
      ? r.statistics
      : {}) as Record<string, unknown>;
    const contentDetails = (r.contentDetails && typeof r.contentDetails === "object"
      ? r.contentDetails
      : {}) as Record<string, unknown>;
    const contentRating = (contentDetails.contentRating &&
        typeof contentDetails.contentRating === "object"
      ? contentDetails.contentRating
      : {}) as Record<string, unknown>;

    const title = cleanText(snippet.title, 140);
    if (!title) continue;

    const tags = Array.isArray(snippet.tags)
      ? snippet.tags.map((t) => cleanText(t, 40)).filter(Boolean).slice(0, 12)
      : [];
    const viewCount = Number(stats.viewCount ?? 0);
    const publishedAt = typeof snippet.publishedAt === "string" ? snippet.publishedAt : "";
    const ageRestricted = contentRating.ytRating === "ytAgeRestricted";

    out.push({
      id: `yt:${id}`,
      provider: "youtube_data_api_v3",
      title,
      creator: snippet.channelTitle ? cleanText(snippet.channelTitle, 80) : null,
      tags,
      url: `https://www.youtube.com/watch?v=${id}`,
      engagementCount: Number.isFinite(viewCount) && viewCount > 0 ? Math.floor(viewCount) : 0,
      publishedAt,
      regionCode: regionCode.toUpperCase(),
      familySafe: !ageRestricted,
    });
  }
  return out;
}

/** Parses official Instagram Graph API media list JSON response (`{ data: [...] }`). */
export function parseInstagramGraphResponse(
  payload: unknown,
  regionCode = "SA",
): OfficialTrendItem[] {
  if (!payload || typeof payload !== "object") return [];
  const data = (payload as { data?: unknown[] }).data;
  if (!Array.isArray(data)) return [];

  const out: OfficialTrendItem[] = [];
  for (const raw of data) {
    if (!raw || typeof raw !== "object") continue;
    const r = raw as Record<string, unknown>;
    const id = typeof r.id === "string" ? r.id.trim() : "";
    if (!/^[A-Za-z0-9_-]{4,64}$/.test(id)) continue;

    const caption = cleanText(r.caption, 160);
    if (!caption) continue;

    const permalink = typeof r.permalink === "string" ? r.permalink.trim() : "";
    let safePermalink: string | null = null;
    try {
      const u = new URL(permalink);
      if (
        u.protocol === "https:" &&
        (u.hostname === "www.instagram.com" || u.hostname === "instagram.com")
      ) {
        safePermalink = u.toString();
      }
    } catch {
      safePermalink = null;
    }
    if (!safePermalink) continue;

    const hashtags = [...caption.matchAll(/#([\p{L}\p{N}_]{2,40})/gu)].map((m) => m[1]).slice(0, 10);
    const likes = Number(r.like_count ?? 0);
    const comments = Number(r.comments_count ?? 0);
    const engagement = (Number.isFinite(likes) && likes > 0 ? Math.floor(likes) : 0) +
      (Number.isFinite(comments) && comments > 0 ? Math.floor(comments) * 3 : 0);

    out.push({
      id: `ig:${id}`,
      provider: "instagram_graph_api",
      title: caption,
      creator: r.username ? cleanText(r.username, 60) : null,
      tags: hashtags,
      url: safePermalink,
      engagementCount: engagement,
      publishedAt: typeof r.timestamp === "string" ? r.timestamp : "",
      regionCode: regionCode.toUpperCase(),
      familySafe: true,
    });
  }
  return out;
}

// ── "Today" Interest Relevance Filter ───────────────────────────────────────

export interface FilterTrendsForTodayOptions {
  interests: readonly string[];
  dislikedTopics?: readonly string[];
  isMinor?: boolean;
  maxItems?: number;
  maxAgeHours?: number;
  nowMs?: number;
}

export interface RankedTrendItem extends OfficialTrendItem {
  matchedInterests: string[];
  relevanceScore: number;
}

function matchesTopic(haystack: string, topic: string): boolean {
  const normTopic = normalizeTerm(topic);
  if (normTopic.length < 2) return false;
  return normalizeTerm(haystack).includes(normTopic);
}

/**
 * Filters official trends to items relevant to the user's interests for "Today".
 * - Excludes disliked topics, stale items, and non-family-safe items for minors.
 * - Requires at least one matching interest when `interests` is non-empty.
 */
export function filterTrendsForToday(
  items: readonly OfficialTrendItem[],
  opts: FilterTrendsForTodayOptions,
): RankedTrendItem[] {
  const nowMs = opts.nowMs ?? Date.now();
  const maxAgeMs = Math.max(1, opts.maxAgeHours ?? 72) * 60 * 60 * 1000;
  const maxItems = Math.max(1, Math.min(20, opts.maxItems ?? 5));
  const interests = (opts.interests ?? []).map((s) => s.trim()).filter((s) => s.length >= 2);
  const dislikes = (opts.dislikedTopics ?? []).map((s) => s.trim()).filter((s) => s.length >= 2);

  if (interests.length === 0) return [];

  const ranked: RankedTrendItem[] = [];
  for (const item of items) {
    if (opts.isMinor === true && !item.familySafe) continue;

    if (item.publishedAt) {
      const pubMs = Date.parse(item.publishedAt);
      if (Number.isFinite(pubMs) && nowMs - pubMs > maxAgeMs) continue;
    }

    const haystack = `${item.title} ${item.creator ?? ""} ${item.tags.join(" ")}`;
    if (dislikes.some((d) => matchesTopic(haystack, d))) continue;

    const matchedInterests = interests.filter((topic) => matchesTopic(haystack, topic));
    if (matchedInterests.length === 0) continue;

    const engagementBoost = Math.log10(Math.max(10, item.engagementCount));
    const relevanceScore = Math.round((matchedInterests.length * 10 + engagementBoost) * 100) / 100;

    ranked.push({
      ...item,
      matchedInterests,
      relevanceScore,
    });
  }

  ranked.sort((a, b) =>
    b.relevanceScore - a.relevanceScore ||
    b.engagementCount - a.engagementCount ||
    a.id.localeCompare(b.id)
  );

  return ranked.slice(0, maxItems);
}

// ── Orchestrated Official Trends Fetcher ────────────────────────────────────

export interface SkippedTrendSource {
  provider: OfficialTrendProvider;
  reason: "flag_disabled" | "missing_api_key" | "fetch_failed" | "http_error";
}

export interface FetchOfficialTrendsInput {
  interests: readonly string[];
  dislikedTopics?: readonly string[];
  regionCode?: string;
  isMinor?: boolean;
  maxItems?: number;
  maxAgeHours?: number;
  nowMs?: number;
  flagEnabled?: boolean;
  env?: Env;
  fetchFn?: typeof fetch;
}

export interface FetchOfficialTrendsResult {
  enabled: boolean;
  items: RankedTrendItem[];
  sourcesUsed: OfficialTrendProvider[];
  skippedSources: SkippedTrendSource[];
}

/**
 * Fetches trends from official YouTube Data API v3 and Instagram Graph API ONLY.
 * Gracefully returns an empty list when flag is OFF or API keys are absent.
 */
export async function fetchOfficialTrends(
  input: FetchOfficialTrendsInput,
): Promise<FetchOfficialTrendsResult> {
  const env = input.env ?? denoEnv;
  const enabled = input.flagEnabled !== undefined
    ? Boolean(input.flagEnabled)
    : officialTrendsEnabled(env);

  if (!enabled) {
    return {
      enabled: false,
      items: [],
      sourcesUsed: [],
      skippedSources: [
        { provider: "youtube_data_api_v3", reason: "flag_disabled" },
        { provider: "instagram_graph_api", reason: "flag_disabled" },
      ],
    };
  }

  const regionCode = /^[A-Z]{2}$/i.test(input.regionCode ?? "")
    ? input.regionCode!.toUpperCase()
    : "SA";
  const doFetch = input.fetchFn ?? fetch;

  const ytKey = (env(YOUTUBE_API_KEY_ENV) ?? "").trim();
  const igToken = (env(INSTAGRAM_GRAPH_TOKEN_ENV) ?? "").trim();
  const igAccountId = (env(INSTAGRAM_ACCOUNT_ID_ENV) ?? "").trim();

  const rawItems: OfficialTrendItem[] = [];
  const sourcesUsed: OfficialTrendProvider[] = [];
  const skippedSources: SkippedTrendSource[] = [];

  // 1. Official YouTube Data API v3
  if (!ytKey) {
    skippedSources.push({ provider: "youtube_data_api_v3", reason: "missing_api_key" });
  } else {
    const ytEndpoint = new URL("https://www.googleapis.com/youtube/v3/videos");
    ytEndpoint.searchParams.set("part", "snippet,statistics,contentDetails");
    ytEndpoint.searchParams.set("chart", "mostPopular");
    ytEndpoint.searchParams.set("regionCode", regionCode);
    ytEndpoint.searchParams.set("maxResults", "25");
    ytEndpoint.searchParams.set("key", ytKey);

    const check = validateOfficialTrendEndpoint(ytEndpoint.toString());
    if (check.allowed) {
      try {
        const res = await doFetch(ytEndpoint.toString(), {
          method: "GET",
          headers: { Accept: "application/json" },
        });
        if (res.ok) {
          rawItems.push(...parseYouTubeVideosResponse(await res.json(), regionCode));
          sourcesUsed.push("youtube_data_api_v3");
        } else {
          skippedSources.push({ provider: "youtube_data_api_v3", reason: "http_error" });
        }
      } catch {
        skippedSources.push({ provider: "youtube_data_api_v3", reason: "fetch_failed" });
      }
    }
  }

  // 2. Official Instagram Graph API
  if (!igToken || !/^\d{5,30}$/.test(igAccountId)) {
    skippedSources.push({ provider: "instagram_graph_api", reason: "missing_api_key" });
  } else {
    const igEndpoint = new URL(`https://graph.facebook.com/v21.0/${igAccountId}/media`);
    igEndpoint.searchParams.set(
      "fields",
      "id,caption,permalink,like_count,comments_count,timestamp,username",
    );
    igEndpoint.searchParams.set("limit", "25");

    const check = validateOfficialTrendEndpoint(igEndpoint.toString());
    if (check.allowed) {
      try {
        const res = await doFetch(igEndpoint.toString(), {
          method: "GET",
          headers: {
            Accept: "application/json",
            Authorization: `Bearer ${igToken}`,
          },
        });
        if (res.ok) {
          rawItems.push(...parseInstagramGraphResponse(await res.json(), regionCode));
          sourcesUsed.push("instagram_graph_api");
        } else {
          skippedSources.push({ provider: "instagram_graph_api", reason: "http_error" });
        }
      } catch {
        skippedSources.push({ provider: "instagram_graph_api", reason: "fetch_failed" });
      }
    }
  }

  const filtered = filterTrendsForToday(rawItems, {
    interests: input.interests,
    dislikedTopics: input.dislikedTopics,
    isMinor: input.isMinor,
    maxItems: input.maxItems,
    maxAgeHours: input.maxAgeHours,
    nowMs: input.nowMs,
  });

  return {
    enabled: true,
    items: filtered,
    sourcesUsed,
    skippedSources,
  };
}
