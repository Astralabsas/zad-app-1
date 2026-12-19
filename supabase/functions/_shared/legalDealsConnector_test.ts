import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  DEALS_AGGREGATOR_FLAG,
  dealsAggregatorEnabled,
  fetchLegalSaudiFeed,
  matchDealsToShoppingList,
  normalizeLegalDeals,
  parseOfficialRssFeed,
  SAUDI_LEGAL_DEAL_SOURCE_IDS,
  validateLegalDealUrl,
} from "./legalDealsConnector.ts";

const envOf = (map: Record<string, string>) => (name: string) => map[name];
const NOW = Date.parse("2026-12-18T12:00:00Z");

Deno.test("legalDealsConnector: ZAD_DEALS_AGGREGATOR flag is OFF by default and exposes exactly 3 Saudi sources", () => {
  assertEquals(dealsAggregatorEnabled(envOf({})), false);
  assertEquals(dealsAggregatorEnabled(envOf({ [DEALS_AGGREGATOR_FLAG]: "1" })), true);
  assertEquals(SAUDI_LEGAL_DEAL_SOURCE_IDS, ["panda_sa", "danube_sa", "amazon_sa_affiliate"]);
});

Deno.test("legalDealsConnector: hard domain allowlist rejects arbitrary URLs, HTTP, scrapers, and cross-source links", () => {
  // Valid allowlisted URLs
  assertEquals(
    validateLegalDealUrl("https://feeds.panda.com.sa/v1/deals.json", "panda_sa", "feed").valid,
    true,
  );
  assertEquals(
    validateLegalDealUrl("https://feeds.danube.sa/weekly.rss", "danube_sa", "feed").valid,
    true,
  );
  assertEquals(
    validateLegalDealUrl("https://www.amazon.sa/dp/B09ABC1234", "amazon_sa_affiliate", "link").valid,
    true,
  );

  // Rejected arbitrary / scraping / HTTP / credentialed / cross-source URLs
  assertEquals(
    validateLegalDealUrl("http://feeds.panda.com.sa/v1/deals.json", "panda_sa", "feed").reason,
    "https_required",
  );
  assertEquals(
    validateLegalDealUrl("https://api.apify.com/v2/acts/scrape-panda", "panda_sa", "feed").reason,
    "disallowed_host",
  );
  assertEquals(
    validateLegalDealUrl("https://evil-scraper.example.com/deals", "panda_sa", "feed").reason,
    "host_not_allowlisted",
  );
  assertEquals(
    validateLegalDealUrl("https://www.danube.sa/product/1", "panda_sa", "link").reason,
    "host_not_allowlisted",
  );
  assertEquals(
    validateLegalDealUrl("https://user:pass@feeds.panda.com.sa/deals", "panda_sa", "feed").reason,
    "forbidden_url_components",
  );
  assertEquals(
    validateLegalDealUrl("https://feeds.panda.com.sa/../../etc/passwd", "panda_sa", "feed").valid,
    false,
  );
});

Deno.test("legalDealsConnector: parses official RSS, normalizes SAR deals, tags Amazon.sa affiliate links, and rejects expired/invalid items", () => {
  const rss = `<?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0"><channel>
      <item>
        <guid>dn-1</guid>
        <title>أرز بسمتي الوليمة 5 كجم</title>
        <link>https://www.danube.sa/products/alwalimah-5kg</link>
        <original_price>48.50 SAR</original_price>
        <sale_price>36.25 SAR</sale_price>
        <expires_at>2026-12-25T00:00:00Z</expires_at>
      </item>
      <item>
        <guid>dn-expired</guid>
        <title>حليب قديم منتهي</title>
        <link>https://www.danube.sa/products/expired</link>
        <original_price>20.00</original_price>
        <sale_price>10.00</sale_price>
        <expires_at>2026-12-01T00:00:00Z</expires_at>
      </item>
      <item>
        <guid>dn-bad-host</guid>
        <title>عرض من موقع غير مسموح</title>
        <link>https://random-blog.example.com/deal</link>
        <original_price>20.00</original_price>
        <sale_price>10.00</sale_price>
      </item>
    </channel></rss>`;

  const parsedRss = parseOfficialRssFeed(rss);
  assertEquals(parsedRss.length, 3);

  const danube = normalizeLegalDeals("danube_sa", parsedRss, { nowMs: NOW });
  assertEquals(danube.deals.length, 1);
  assertEquals(danube.rejectedCount, 2);
  assertEquals(danube.deals[0].unitSavingsSar, 12.25);
  assertEquals(danube.deals[0].isAffiliate, false);
  assertStringIncludes(danube.deals[0].attributionAr, "الدانوب");

  const env = envOf({ AMAZON_ASSOCIATE_TAG_SA: "zad-sa-21" });
  const amazon = normalizeLegalDeals(
    "amazon_sa_affiliate",
    [
      {
        id: "amz-1",
        title: "زيت زيتون عضوي 1 لتر",
        originalPriceSar: 65.0,
        dealPriceSar: 49.95,
        url: "https://www.amazon.sa/dp/B09XYZ1234?tag=other-21",
        expiresAt: "2026-12-25T00:00:00Z",
      },
    ],
    { nowMs: NOW, env },
  );
  assertEquals(amazon.deals.length, 1);
  assertEquals(amazon.deals[0].isAffiliate, true);
  assertEquals(amazon.deals[0].unitSavingsSar, 15.05);
  assertStringIncludes(amazon.deals[0].url, "tag=zad-sa-21");
  assertStringIncludes(amazon.deals[0].attributionEn, "Affiliate link");
});

Deno.test("legalDealsConnector: matches shopping list items and computes exact SAR savings without float drift", () => {
  const env = envOf({ [DEALS_AGGREGATOR_FLAG]: "1", AMAZON_ASSOCIATE_TAG_SA: "zad-sa-21" });
  const panda = normalizeLegalDeals(
    "panda_sa",
    [
      {
        id: "p-milk",
        title: "حليب المراعي طازج 2 لتر",
        originalPriceSar: 13.75,
        dealPriceSar: 10.45,
        url: "https://www.panda.com.sa/deals/almarai-2l",
      },
      {
        id: "p-milk-weak",
        title: "حليب المراعي 2 لتر عرض عادي",
        originalPriceSar: 13.75,
        dealPriceSar: 12.75,
        url: "https://www.panda.com.sa/deals/almarai-weak",
      },
    ],
    { nowMs: NOW, env },
  ).deals;

  const amz = normalizeLegalDeals(
    "amazon_sa_affiliate",
    [
      {
        id: "a-oil",
        title: "زيت زيتون بكر ممتاز 1 لتر",
        originalPriceSar: 59.9,
        dealPriceSar: 44.6,
        url: "https://www.amazon.sa/dp/B09OIL1234",
      },
    ],
    { nowMs: NOW, env },
  ).deals;

  // Flag OFF returns empty matches
  const offRes = matchDealsToShoppingList(
    [{ itemName: "حليب المراعي", quantity: 3 }],
    [...panda, ...amz],
    { env: envOf({}) },
  );
  assertEquals(offRes.enabled, false);
  assertEquals(offRes.matches.length, 0);
  assertEquals(offRes.totalSavingsSar, 0);

  // Flag ON picks highest savings deal per item and computes exact SAR total:
  // Milk: (13.75 - 10.45) = 3.30 * 3 = 9.90 SAR
  // Olive oil: (59.90 - 44.60) = 15.30 * 2 = 30.60 SAR
  // Combined exact savings: 40.50 SAR
  const onRes = matchDealsToShoppingList(
    [
      { itemName: "حليب المراعي", quantity: 3 },
      { itemName: "زيت زيتون", quantity: 2 },
      { itemName: "ملح بحري", quantity: 1 },
    ],
    [...panda, ...amz],
    { env },
  );
  assertEquals(onRes.enabled, true);
  assertEquals(onRes.matches.length, 2);
  assertEquals(onRes.matches[0].deal.id, "p-milk");
  assertEquals(onRes.matches[0].totalSavingsSar, 9.9);
  assertEquals(onRes.matches[1].deal.id, "a-oil");
  assertEquals(onRes.matches[1].totalSavingsSar, 30.6);
  assertEquals(onRes.totalSavingsSar, 40.5);
});

Deno.test("legalDealsConnector: fetchLegalSaudiFeed blocks unallowlisted URL before fetch and parses allowlisted JSON", async () => {
  let fetchCalled = 0;
  const mockFetch: typeof fetch = () => {
    fetchCalled++;
    return Promise.resolve(
      new Response(
        JSON.stringify({
          deals: [
            {
              id: "p-1",
              title: "دجاج طازج 1000 جم",
              originalPriceSar: 22.0,
              dealPriceSar: 16.5,
              url: "https://www.panda.com.sa/deals/chicken-1kg",
            },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      ),
    );
  };

  // Unallowlisted URL must be rejected without calling fetch
  const blocked = await fetchLegalSaudiFeed({
    sourceId: "panda_sa",
    feedUrl: "https://scraperapi.com/panda",
    env: envOf({ [DEALS_AGGREGATOR_FLAG]: "1" }),
    fetchFn: mockFetch,
  });
  assertEquals(blocked.ok, false);
  assertEquals(blocked.error, "disallowed_host");
  assertEquals(fetchCalled, 0);

  // Allowlisted Panda JSON feed succeeds
  const ok = await fetchLegalSaudiFeed({
    sourceId: "panda_sa",
    feedUrl: "https://feeds.panda.com.sa/v1/saudi-deals.json",
    env: envOf({ [DEALS_AGGREGATOR_FLAG]: "1" }),
    fetchFn: mockFetch,
    nowMs: NOW,
  });
  assertEquals(fetchCalled, 1);
  assertEquals(ok.ok, true);
  assertEquals(ok.deals.length, 1);
  assertEquals(ok.deals[0].unitSavingsSar, 5.5);
});
