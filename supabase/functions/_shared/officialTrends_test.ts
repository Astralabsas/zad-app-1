import { assertEquals } from "jsr:@std/assert@1";
import {
  fetchOfficialTrends,
  filterTrendsForToday,
  INSTAGRAM_ACCOUNT_ID_ENV,
  INSTAGRAM_GRAPH_TOKEN_ENV,
  OFFICIAL_TRENDS_FLAG,
  officialTrendsEnabled,
  parseInstagramGraphResponse,
  parseYouTubeVideosResponse,
  validateOfficialTrendEndpoint,
  YOUTUBE_API_KEY_ENV,
} from "./officialTrends.ts";

const envOf = (map: Record<string, string>) => (name: string) => map[name];
const NOW = Date.parse("2026-12-18T12:00:00Z");

Deno.test("officialTrends: ZAD_OFFICIAL_TRENDS flag is OFF by default", () => {
  assertEquals(officialTrendsEnabled(envOf({})), false);
  assertEquals(officialTrendsEnabled(envOf({ [OFFICIAL_TRENDS_FLAG]: "0" })), false);
  assertEquals(officialTrendsEnabled(envOf({ [OFFICIAL_TRENDS_FLAG]: "1" })), true);
  assertEquals(officialTrendsEnabled(envOf({ [OFFICIAL_TRENDS_FLAG]: "true" })), true);
});

Deno.test("officialTrends: strictly allows YouTube Data API v3 + Instagram Graph API and explicitly rejects TikTok/Meta scraping", () => {
  // Allowed official endpoints
  assertEquals(
    validateOfficialTrendEndpoint("https://www.googleapis.com/youtube/v3/videos?chart=mostPopular").allowed,
    true,
  );
  assertEquals(
    validateOfficialTrendEndpoint("https://graph.facebook.com/v21.0/17841400000/media").allowed,
    true,
  );
  assertEquals(
    validateOfficialTrendEndpoint("https://graph.instagram.com/v21.0/me/media").allowed,
    true,
  );

  // Explicitly rejected TikTok / Meta web scraping / scraper proxies
  assertEquals(
    validateOfficialTrendEndpoint("https://www.tiktok.com/api/recommend/item_list/").reason,
    "tiktok_scraping_forbidden",
  );
  assertEquals(
    validateOfficialTrendEndpoint("https://www.instagram.com/explore/tags/ramadan/?__a=1").reason,
    "meta_scraping_forbidden",
  );
  assertEquals(
    validateOfficialTrendEndpoint("https://m.facebook.com/trends").reason,
    "meta_scraping_forbidden",
  );
  assertEquals(
    validateOfficialTrendEndpoint("https://api.apify.com/v2/acts/tiktok-scraper").reason,
    "unofficial_scraper_forbidden",
  );
  assertEquals(
    validateOfficialTrendEndpoint("https://tiktok-unofficial.p.rapidapi.com/trending").reason,
    "unofficial_scraper_forbidden",
  );
  assertEquals(
    validateOfficialTrendEndpoint("http://www.googleapis.com/youtube/v3/videos").reason,
    "https_required",
  );
});

Deno.test("officialTrends: gracefully returns empty list with zero fetches when flag is OFF or API keys are absent", async () => {
  let fetchCount = 0;
  const mockFetch: typeof fetch = () => {
    fetchCount++;
    return Promise.resolve(new Response("{}"));
  };

  // Flag OFF
  const offRes = await fetchOfficialTrends({
    interests: ["طبخ", "توفير"],
    env: envOf({ [YOUTUBE_API_KEY_ENV]: "key-1" }),
    fetchFn: mockFetch,
  });
  assertEquals(offRes.enabled, false);
  assertEquals(offRes.items, []);
  assertEquals(fetchCount, 0);

  // Flag ON, both API keys absent -> graceful empty list, zero fetches
  const missingKeys = await fetchOfficialTrends({
    interests: ["طبخ", "توفير"],
    env: envOf({ [OFFICIAL_TRENDS_FLAG]: "1" }),
    fetchFn: mockFetch,
  });
  assertEquals(missingKeys.enabled, true);
  assertEquals(missingKeys.items, []);
  assertEquals(missingKeys.sourcesUsed, []);
  assertEquals(missingKeys.skippedSources, [
    { provider: "youtube_data_api_v3", reason: "missing_api_key" },
    { provider: "instagram_graph_api", reason: "missing_api_key" },
  ]);
  assertEquals(fetchCount, 0);
});

Deno.test("officialTrends: parses official YouTube + Instagram Graph responses and filters for user interests in Today", async () => {
  const seenUrls: string[] = [];
  const mockFetch: typeof fetch = (input) => {
    const url = typeof input === "string" ? input : input.toString();
    seenUrls.push(url);
    if (url.startsWith("https://www.googleapis.com/youtube/v3/videos")) {
      return Promise.resolve(
        new Response(
          JSON.stringify({
            items: [
              {
                id: "abc123XYZ01",
                snippet: {
                  title: "وصفات طبخ سريعة للغداء وتوفير الميزانية",
                  channelTitle: "مطبخ البيت",
                  tags: ["طبخ", "ميزانية"],
                  publishedAt: "2026-12-18T08:00:00Z",
                },
                statistics: { viewCount: "180000" },
              },
              {
                id: "old999XYZ02",
                snippet: {
                  title: "وصفة طبخ قديمة جداً",
                  channelTitle: "قديم",
                  tags: ["طبخ"],
                  publishedAt: "2026-11-01T08:00:00Z",
                },
                statistics: { viewCount: "900000" },
              },
              {
                id: "age888XYZ03",
                snippet: {
                  title: "محتوى طبخ غير مناسب للأطفال",
                  channelTitle: "قناة",
                  tags: ["طبخ"],
                  publishedAt: "2026-12-18T09:00:00Z",
                },
                statistics: { viewCount: "50000" },
                contentDetails: { contentRating: { ytRating: "ytAgeRestricted" } },
              },
            ],
          }),
          { status: 200 },
        ),
      );
    }
    return Promise.resolve(
      new Response(
        JSON.stringify({
          data: [
            {
              id: "179000001",
              caption: "أفضل أفكار تنظيم المطبخ و #توفير مصاريف البيت #طبخ",
              permalink: "https://www.instagram.com/p/C_demo123/",
              like_count: 14500,
              comments_count: 320,
              timestamp: "2026-12-18T10:00:00Z",
              username: "home_tips_sa",
            },
            {
              id: "179000002",
              caption: "أخبار كرة القدم اليوم #رياضة",
              permalink: "https://www.instagram.com/p/C_sports/",
              like_count: 85000,
              comments_count: 1200,
              timestamp: "2026-12-18T10:00:00Z",
              username: "sports_sa",
            },
          ],
        }),
        { status: 200 },
      ),
    );
  };

  const res = await fetchOfficialTrends({
    interests: ["طبخ", "توفير"],
    isMinor: true,
    nowMs: NOW,
    env: envOf({
      [OFFICIAL_TRENDS_FLAG]: "1",
      [YOUTUBE_API_KEY_ENV]: "yt-secret-test-key",
      [INSTAGRAM_GRAPH_TOKEN_ENV]: "ig-secret-test-token",
      [INSTAGRAM_ACCOUNT_ID_ENV]: "17841400001234",
    }),
    fetchFn: mockFetch,
  });

  assertEquals(res.enabled, true);
  assertEquals(res.sourcesUsed, ["youtube_data_api_v3", "instagram_graph_api"]);
  assertEquals(res.skippedSources, []);
  assertEquals(seenUrls.length, 2);

  // Stale item, age-restricted item (minor=true), and unrelated sports item are all filtered out
  assertEquals(res.items.length, 2);
  assertEquals(res.items.map((i) => i.provider).sort(), [
    "instagram_graph_api",
    "youtube_data_api_v3",
  ]);
  // Never leaks API secrets in output
  const serialized = JSON.stringify(res);
  assertEquals(serialized.includes("yt-secret-test-key"), false);
  assertEquals(serialized.includes("ig-secret-test-token"), false);
});

Deno.test("officialTrends: filterTrendsForToday excludes disliked topics and handles empty interests", () => {
  const items = [
    ...parseYouTubeVideosResponse({
      items: [
        {
          id: "vid1234567",
          snippet: {
            title: "قهوة مختصة في الرياض",
            channelTitle: "قهوة",
            tags: ["قهوة"],
            publishedAt: "2026-12-18T11:00:00Z",
          },
          statistics: { viewCount: "10000" },
        },
      ],
    }),
    ...parseInstagramGraphResponse({
      data: [
        {
          id: "ig_999111",
          caption: "قهوة مع إعلان قروض ومضاربة",
          permalink: "https://www.instagram.com/p/C_bad/",
          like_count: 5000,
          comments_count: 10,
          timestamp: "2026-12-18T11:00:00Z",
        },
      ],
    }),
  ];

  assertEquals(filterTrendsForToday(items, { interests: [], nowMs: NOW }), []);

  const filtered = filterTrendsForToday(items, {
    interests: ["قهوة"],
    dislikedTopics: ["قروض"],
    nowMs: NOW,
  });
  assertEquals(filtered.length, 1);
  assertEquals(filtered[0].id, "yt:vid1234567");
});
