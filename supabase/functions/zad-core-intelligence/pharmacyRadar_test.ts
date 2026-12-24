import { assert, assertEquals } from "jsr:@std/assert@1";
import { googlePharmacyHours, googleWeek, guardedGoogleNearby, parseHoursPlaces } from "./googlePlaces.ts";
import { memoryBudgetStore } from "../_shared/budgetGuard.ts";
import {
  chainBranchesFrom,
  mergeGoogle,
  mergePharmacies,
  needsGoogle,
  openAt,
  parseOpeningHours,
  parseOverpass,
  PHARMACY_CHAINS,
  pharmacyRadar,
  pharmacySignal,
  type RadarDeps,
  readRadarInput,
  readSignalInput,
  searchResults,
  sortPharmacies,
} from "./pharmacyRadar.ts";

const at = { day: 0, minute: 23 * 60 };

Deno.test("opening_hours: the common forms, past midnight, and anything else is unknown", () => {
  assert(openAt(parseOpeningHours("24/7")!, 3, 4 * 60));
  const night = parseOpeningHours("Mo-Th 09:00-02:00; Fr off")!;
  assert(openAt(night, 0, 23 * 60));
  assert(openAt(night, 1, 60), "Monday night runs into Tuesday");
  assert(openAt(night, 4, 60), "Thursday night into Friday");
  assert(!openAt(night, 4, 12 * 60));
  assert(!openAt(parseOpeningHours("Mo-Su 09:00-17:00; PH off")!, 0, 18 * 60));
  assertEquals(parseOpeningHours("Mo-Fr sunrise-sunset"), null);
  assertEquals(parseOpeningHours("by appointment"), null);
  assertEquals(parseOpeningHours(""), null);
});

Deno.test("OpenStreetMap rows: phone and hours as written, unnamed ones dropped", () => {
  const out = parseOverpass({
    elements: [
      { lat: 30, lon: 31, tags: { name: "صيدلية أ", phone: "+20 100 000 0000; 123", opening_hours: "24/7" } },
      { center: { lat: 30.001, lon: 31 }, tags: { name: "صيدلية ب" } },
      { lat: 30, lon: 31, tags: {} },
    ],
  });
  assertEquals(out.length, 2);
  assertEquals(out[0].phone, "+201000000000");
  assertEquals(out[1].week, null);
});

const chain = { id: "c", names: ["العزبي"], page: "https://example.test/branches" };
const html = `<script type="application/ld+json">{"@graph":[{"@type":"Pharmacy","telephone":"19600",
  "geo":{"latitude":30.0001,"longitude":31},
  "openingHoursSpecification":[{"dayOfWeek":["https://schema.org/Monday"],"opens":"00:00","closes":"23:59"}]},
  {"@type":"Pharmacy","telephone":"1"}]}</script>`;

Deno.test("official source first, then OpenStreetMap, then Google fills only what is missing", () => {
  const branches = chainBranchesFrom(html, chain);
  assertEquals(branches.length, 1, "a branch without a point is not matched to anything");
  const merged = mergePharmacies({ lat: 30, lon: 31 }, at, [chain], branches, [
    { name: "صيدلية العزبي", lat: 30, lon: 31, phone: "111111", week: parseOpeningHours("Mo 09:00-10:00") },
    { name: "صيدلية النور", lat: 30.002, lon: 31, phone: null, week: null },
  ]);
  assertEquals([merged[0].hours_source, merged[0].phone, merged[0].open], ["official", "19600", true]);
  assertEquals([merged[1].hours_source, merged[1].open], [null, null]);
  assert(needsGoogle(merged));

  const google = parseHoursPlaces({
    places: [
      {
        id: "g1",
        displayName: { text: "صيدلية النور" },
        location: { latitude: 30.002, longitude: 31 },
        nationalPhoneNumber: "010 1111",
        currentOpeningHours: { openNow: false },
        regularOpeningHours: { periods: [{ open: { day: 1, hour: 9 }, close: { day: 1, hour: 22 } }] },
      },
      { id: "g2", displayName: { text: "New Pharmacy" }, location: { latitude: 30.01, longitude: 31 } },
      {
        id: "g3",
        displayName: { text: "العزبي" },
        location: { latitude: 30, longitude: 31 },
        currentOpeningHours: { openNow: false },
      },
    ],
  });
  const all = mergeGoogle({ lat: 30, lon: 31 }, at, merged, google);
  assertEquals([all[0].hours_source, all[0].open, all[0].place_id], ["official", true, "g3"], "never overrides");
  assertEquals([all[1].hours_source, all[1].open, all[1].today, all[1].phone], ["google", false, "09:00-22:00", "0101111"]);
  assertEquals([all[2].name_from_google, all[2].open, all[2].hours_source], [true, null, null], "no hours = unknown");
  assertEquals(sortPharmacies(all).map((p) => p.open), [true, null, false]);
});

Deno.test("Google periods: always open is one period with no close", () => {
  assert(googleWeek([{ open: { day: 0, hour: 0, minute: 0 } }])!.every((d) => d[0][1] === 1440));
  assertEquals(googleWeek([]), null);
});

Deno.test("Google asks only for what the screen shows", async () => {
  let mask = "";
  await googlePharmacyHours((_u, init) => {
    mask = (init!.headers as Record<string, string>)["X-Goog-FieldMask"];
    return Promise.resolve(new Response("{}"));
  }, [{ name: "k", key: "k" }], { lat: 30, lon: 31, radius: 1000 });
  assert(!mask.includes("rating") && !mask.includes("*"));
});

Deno.test("search results: no social sites, shops or substitute pages", () => {
  const out = searchResults([
    { title: "دواء", url: "https://www.facebook.com/x" },
    { title: "بديل كونكور", url: "https://a.test/1" },
    { title: "x", url: "https://www.amazon.eg/dp/1" },
    { title: "صيدلية", url: "https://pharmacy.test/p" },
  ]);
  assertEquals(out, [{ title: "صيدلية", url: "https://pharmacy.test/p" }]);
});

function deps(over: Partial<RadarDeps> & { rpcs?: Record<string, unknown> } = {}) {
  const calls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const cache = new Map<string, Record<string, unknown>>();
  const d: RadarDeps = {
    fetch: () =>
      Promise.resolve(Response.json({ elements: [{ lat: 30, lon: 31, tags: { name: "صيدلية أ" } }] })),
    cacheGet: (k) => Promise.resolve(cache.get(k) ?? null),
    cacheSet: (k, _a, v) => Promise.resolve(void cache.set(k, v)),
    rpc: (fn, args) => {
      calls.push({ fn, args });
      return Promise.resolve({ data: over.rpcs?.[fn] ?? null, error: null });
    },
    googleHours: () =>
      Promise.resolve([{ place_id: "g1", name: "G Pharmacy", lat: 30.01, lon: 31, phone: null, openNow: true, week: null }]),
    reverseCity: () => Promise.resolve("القاهرة"),
    fallbackList: () => Promise.resolve([]),
    search: () => Promise.resolve([{ title: "t", url: "https://a.test" }]),
    chains: PHARMACY_CHAINS,
    renderChainPage: () => Promise.resolve(null),
    background: () => {},
    ...over,
  };
  return { d, calls, cache };
}

const input = readRadarInput({ lat: 30.00001, lon: 31, day: 0, minute: 60, medicine: "lantus", search: true })!;

Deno.test("radar: Google only inside the quota, and nothing from Google is cached", async () => {
  const off = deps({ rpcs: { zad_places_quota_take: false } });
  const closed = await pharmacyRadar(off.d, "u", input) as { pharmacies: Array<{ open: unknown }>; web: unknown[] };
  assertEquals(closed.pharmacies.map((p) => p.open), [null], "no source = unknown");
  assertEquals(closed.web, []);

  const on = deps({
    rpcs: {
      zad_places_quota_take: true,
      zad_google_budget_take: { allowed: true, reason: "ok" },
      zad_pharmacy_signals_read: { matches: [{ i: 1, kind: "sold", week: "2026-11-30" }], medicine: [] },
    },
  });
  const r = await pharmacyRadar(on.d, "u", input) as { pharmacies: Array<{ name: string; signals: unknown[] }> };
  assertEquals(r.pharmacies[0].name, "G Pharmacy", "open first");
  assertEquals(r.pharmacies[1].signals, [{ kind: "sold", week: "2026-11-30" }]);
  assert(![...on.cache.values()].some((v) => JSON.stringify(v).includes("G Pharmacy")), "Google content is never stored");

  // Budget guard exhausted -> fail closed, skip Google hours, fall back cleanly to OSM list.
  let googleCalled = false;
  const capped = deps({
    rpcs: {
      zad_places_quota_take: true,
      zad_google_budget_take: { allowed: false, reason: "bucket_cap_exhausted" },
    },
    googleHours: () => {
      googleCalled = true;
      return Promise.resolve([]);
    },
  });
  const fallback = await pharmacyRadar(capped.d, "u", input) as { pharmacies: Array<{ name: string; open: unknown }> };
  assertEquals(googleCalled, false, "exhausted google_pharmacy_paid must never call Google Places");
  assertEquals(fallback.pharmacies.map((p) => p.name), ["صيدلية أ"]);
  assertEquals(fallback.pharmacies.map((p) => p.open), [null]);

  // No Google Places keys configured -> zero quota and zero google_pharmacy_paid budget spend.
  let noKeysGoogleCalled = false;
  const noKeysBudget = memoryBudgetStore();
  const noKeys = deps({
    hasGoogleKeys: false,
    budgetStore: noKeysBudget,
    rpcs: { zad_places_quota_take: true },
    googleHours: () => {
      noKeysGoogleCalled = true;
      return Promise.resolve([]);
    },
  });
  await pharmacyRadar(noKeys.d, "u", input);
  assertEquals(noKeysGoogleCalled, false);
  assertEquals(noKeys.calls.filter((c) => c.fn === "zad_places_quota_take" && c.args.p_bucket === "hours").length, 0);
  assertEquals(noKeysBudget.snapshot().buckets.google_pharmacy_paid.spentUsd, 0);
});

Deno.test("a signal asks for consent before anything, and never keeps a map name", async () => {
  const signal = readSignalInput({ kind: "visited", pharmacy: "x", lat: 30, lon: 31 })!;
  let asked = false;
  const no = deps({ rpcs: { zad_pharmacy_sharing_service: false }, reverseCity: () => (asked = true, Promise.resolve("c")) });
  assertEquals(await pharmacySignal(no.d, "u", signal), { ok: false, reason: "not_sharing" });
  assert(!asked);

  const yes = deps({ rpcs: { zad_pharmacy_sharing_service: true, zad_pharmacy_signal_service: { ok: true } } });
  await pharmacySignal(yes.d, "u", signal);
  await pharmacySignal(yes.d, "u", readSignalInput({ kind: "open", pharmacy: "g", lat: 30, lon: 31, name_from_google: true })!);
  await pharmacySignal(yes.d, "u", readSignalInput({ kind: "open", pharmacy: "o", lat: 30, lon: 31 })!);
  assertEquals(
    yes.calls.filter((c) => c.fn === "zad_pharmacy_signal_service").map((c) => c.args.p_keep_name),
    [false, false, true],
  );
  assertEquals(readSignalInput({ kind: "sold", pharmacy: "x", lat: 30, lon: 31 }), null, "sold comes from receipts only");
});

Deno.test("guardedGoogleNearby: enforces google_maps_paid $2.50 cap, Rewarded Ad gate, and pharmacy Family Care exemption", async () => {
  let fetched = 0;
  const okFetch: typeof fetch = () => {
    fetched++;
    return Promise.resolve(Response.json({
      places: [{ displayName: { text: "سوبرماركت النور" }, location: { latitude: 30, longitude: 31 } }],
    }));
  };
  const keys = [{ name: "GOOGLE_PLACES_API_KEY", key: "k-secret" }];
  const store = memoryBudgetStore();

  // 1) Free user without Rewarded Ad on supermarket -> denied before touching quota or Google Places
  let quotaCalls = 0;
  const blockedAd = await guardedGoogleNearby(
    {
      fetch: okFetch,
      keys,
      budgetStore: store,
      adGate: { tier: "free", hasRewardedAdCredit: false, familyCare: { feature: "nearby_pois", text: "supermarket" } },
      takeDailyQuota: () => (quotaCalls++, Promise.resolve(true)),
      waiting: true,
    },
    { lat: 30, lon: 31, tag: "supermarket", radius: 2000 },
  );
  assertEquals(blockedAd, null);
  assertEquals(quotaCalls, 0);
  assertEquals(fetched, 0);

  // 2) Free user without Rewarded Ad on pharmacy -> Family Care exempt, allowed and deducts from google_maps_paid
  const pharmacyOk = await guardedGoogleNearby(
    {
      fetch: okFetch,
      keys,
      budgetStore: store,
      adGate: { tier: "free", hasRewardedAdCredit: false, familyCare: { feature: "pharmacy", text: "pharmacy" } },
      takeDailyQuota: () => (quotaCalls++, Promise.resolve(true)),
      waiting: true,
    },
    { lat: 30, lon: 31, tag: "pharmacy", radius: 2000 },
  );
  assert(pharmacyOk && pharmacyOk.places.length === 1);
  assertEquals(fetched, 1);
  assertEquals(store.snapshot().buckets.google_maps_paid.spentUsd, 0.032);

  // 3) Exhausted google_maps_paid ($2.50) -> fails closed, returns null so caller falls back to LocationIQ / OSM
  const full = memoryBudgetStore({ google_maps_paid: 2.5 });
  const capped = await guardedGoogleNearby(
    {
      fetch: okFetch,
      keys,
      budgetStore: full,
      adGate: { tier: "pro", isPaidSubscriber: true },
      takeDailyQuota: () => Promise.resolve(true),
      waiting: true,
    },
    { lat: 30, lon: 31, tag: "supermarket", radius: 2000 },
  );
  assertEquals(capped, null);
  assertEquals(fetched, 1, "exhausted google_maps_paid must never call Google Places");
});

Deno.test("guardedGoogleNearby: nobody waiting never reaches Google, quota or budget", async () => {
  let touched = 0;
  const store = memoryBudgetStore();
  const found = await guardedGoogleNearby(
    {
      fetch: () => (touched++, Promise.resolve(Response.json({ places: [] }))),
      keys: [{ name: "GOOGLE_PLACES_API_KEY", key: "k" }],
      budgetStore: store,
      adGate: { tier: "pro", isPaidSubscriber: true },
      takeDailyQuota: () => (touched++, Promise.resolve(true)),
      waiting: false,
    },
    { lat: 30, lon: 31, tag: "supermarket", radius: 2000 },
  );
  assertEquals(found, null);
  assertEquals(touched, 0);
  assertEquals(store.snapshot().buckets.google_maps_paid?.spentUsd ?? 0, 0);
});
