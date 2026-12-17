import { assert, assertEquals } from "jsr:@std/assert@1";
import { type LookupDeps, medicinePriceLookup, type PriceResult, priceIn, pricesFromHits } from "./medicinePriceLookup.ts";

const NOW = Date.parse("2026-12-06T10:00:00Z");
function deps(hits: Array<{ title: string; url: string; snippet: string }>) {
  const cache = new Map<string, { results: PriceResult[] }>();
  const queries: string[] = [];
  const d: LookupDeps = {
    search: (q) => { queries.push(q); return Promise.resolve(hits); },
    cacheGet: (k) => Promise.resolve(cache.get(k) ?? null),
    cacheSet: (k, v) => { cache.set(k, v); return Promise.resolve(); },
    now: () => NOW,
  };
  return { d, queries, cache };
}

Deno.test("found: price with its source and date, official first and labelled", async () => {
  const { d } = deps([
    { title: "بنادول اكسترا 500 مجم", url: "https://pharm.example.com/p1", snippet: "بنادول اكسترا 500 مجم السعر ٨٥ ريال" },
    { title: "Panadol Extra 500 mg", url: "https://www.sfda.gov.sa/list", snippet: "بنادول اكسترا 500 مجم - 70.5 ريال" },
  ]);
  const r = await medicinePriceLookup(d, { name: "بنادول اكسترا", strength: "500 مجم", country: "SA" });
  assert(r.ok);
  assertEquals(r.results.length, 2);
  assertEquals(r.results[0].label, "official");
  assertEquals(r.results[0].price, 70.5);
  assertEquals(r.results[1], {
    store: "pharm.example.com", price: 85, currency: "SAR", source_url: "https://pharm.example.com/p1",
    label: "store", fetched_at: "2026-12-06T10:00:00.000Z",
  });
});

Deno.test("not found: no number, wrong currency, other product, http link, unsupported country", async () => {
  const hits = [
    { title: "بنادول 500 مجم", url: "https://a.example.com", snippet: "متوفر الآن بدون سعر" },
    { title: "بنادول 500 مجم", url: "https://b.example.com", snippet: "بنادول 500 مجم 12 ريال" },
    { title: "فيتامين سي", url: "https://c.example.com", snippet: "فيتامين سي 50 جنيه" },
    { title: "بنادول 500 مجم", url: "http://d.example.com", snippet: "بنادول 500 مجم 50 جنيه" },
  ];
  const { d } = deps(hits);
  const r = await medicinePriceLookup(d, { name: "بنادول", strength: "500 مجم", country: "EG" });
  assert(r.ok);
  assertEquals(r.results, []);
  assertEquals(await medicinePriceLookup(d, { name: "بنادول", country: "XX" }), { ok: false, reason: "country_unsupported" });
  assertEquals(await medicinePriceLookup(d, { name: "", country: "EG" }), { ok: false, reason: "bad_input" });
});

Deno.test("strength must match, so another strength's price is never shown", () => {
  const hit = [{ title: "Augmentin 625", url: "https://a.example.com", snippet: "Augmentin 625 mg 100 جنيه" }];
  assertEquals(pricesFromHits(hit, "EG", "Augmentin", "1 g", "t"), []);
  assertEquals(pricesFromHits(hit, "EG", "Augmentin", "625 mg", "t").length, 1);
});

Deno.test("cache hit: second call does not search", async () => {
  const { d, queries } = deps([{ title: "بنادول", url: "https://a.example.com", snippet: "بنادول 40 جنيه" }]);
  const a = await medicinePriceLookup(d, { name: "بنادول", country: "EG" });
  const b = await medicinePriceLookup(d, { name: "بنادول", country: "EG" });
  assert(a.ok && b.ok);
  assertEquals(a.from, "search");
  assertEquals(b.from, "cache");
  assertEquals(queries.length, 1);
});

Deno.test("the query holds the product text and the country only", async () => {
  const { d, queries } = deps([]);
  await medicinePriceLookup(d, { name: "Augmentin", strength: "1 g", form: "tablet", country: "SA" });
  assertEquals(queries, ["Augmentin 1 g tablet سعر السعودية"]);
});

Deno.test("price parsing: arabic digits, thousands commas, dotted abbreviations, no invented numbers", () => {
  assertEquals(priceIn("السعر ٩٩ جنيه فقط", "EG"), 99);
  assertEquals(priceIn("السعر ٩٩٫٥ جنيه", "EG"), 99.5);
  assertEquals(priceIn("السعر 1,250.50 جنيه", "EG"), 1250.5);
  assertEquals(priceIn("L.E. 85", "EG"), 85);
  assertEquals(priceIn("120 ج.م.", "EG"), 120);
  assertEquals(priceIn("EGP 120.50", "EG"), 120.5);
  assertEquals(priceIn("الكمية 30 قرص", "EG"), null);
});

Deno.test("dose spacing and short names match, and search failure is never cached for 24h", async () => {
  const hits = [{ title: "Augmentin 1 g", url: "https://a.example.com", snippet: "Augmentin 1 g 150 ريال" }];
  assertEquals(pricesFromHits(hits, "SA", "Augmentin 1g", "1 g", "t").length, 1);
  const d3 = [{ title: "Vitamin D3", url: "https://a.example.com", snippet: "D3 60 جنيه" }];
  assertEquals(pricesFromHits(d3, "EG", "D3", null, "t").length, 1);

  const cache = new Map<string, { results: PriceResult[] }>();
  let calls = 0;
  const d: LookupDeps = {
    search: () => {
      calls++;
      if (calls === 1) return Promise.reject(new Error("timeout"));
      return Promise.resolve([{ title: "بنادول", url: "https://a.example.com", snippet: "بنادول 40 ريال" }]);
    },
    cacheGet: (k) => Promise.resolve(cache.get(k) ?? null),
    cacheSet: (k, v) => { cache.set(k, v); return Promise.resolve(); },
    now: () => NOW,
  };
  const first = await medicinePriceLookup(d, { name: "بنادول", country: " sa " });
  assertEquals(first, { ok: true, results: [], from: "search" });
  const second = await medicinePriceLookup(d, { name: "بنادول", country: "SA" });
  assert(second.ok);
  assertEquals(second.results.length, 1);
  assertEquals(calls, 2);
});
