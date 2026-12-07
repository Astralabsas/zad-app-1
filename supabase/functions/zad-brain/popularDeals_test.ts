import { assert, assertEquals } from "jsr:@std/assert@1";
import { describeChatDeals, loadPopular } from "./chatDeals.ts";

Deno.test("empty result with popular stores lists them instead of the dead end", () => {
  const out = describeChatDeals(
    { deals: [], codes: [], popular: { stores: [{ store: "Noon", url: "https://www.noon.com/egypt-en/", affiliate: false }], pages: [{ name: "#ملابس", url: "https://www.tiktok.com/tag/x" }] } },
    "", "",
  );
  assert(out.includes("Noon — https://www.noon.com/egypt-en/") && out.includes("#ملابس"));
});

Deno.test("no popular and nothing found keeps the old message", () => {
  assert(describeChatDeals({ deals: [], codes: [] }, "", "").startsWith("مفيش عروض متخزنة"));
});

// deno-lint-ignore no-explicit-any
function fakeSb(tables: Record<string, any[]>, calls: string[] = []): any {
  return {
    from(t: string) {
      calls.push(t);
      const q = {
        select: () => q, eq: (c: string, v: unknown) => { if (c === "user_id") calls.push(`user:${v}`); return q; },
        gte: () => q, order: () => q, limit: () => q,
        then: (ok: (r: unknown) => unknown) => Promise.resolve({ data: tables[t] ?? [] }).then(ok),
      };
      return q;
    },
  };
}
const STORES = [
  { country: "EG", store_key: "noon", name: "Noon", url: "https://www.noon.com/egypt-en/", category: "general", affiliate_network: null, rank: 1 },
  { country: "EG", store_key: "carrefour", name: "Carrefour", url: "https://www.carrefouregypt.com/", category: "grocery", affiliate_network: null, rank: 2 },
];

Deno.test("loadPopular: personal traits reorder; reads only the signed-in user's twin rows", async () => {
  const calls: string[] = [];
  const sb = fakeSb({ zad_popular_stores: STORES, zad_my_all_traits: [{ trait: "consumption", key: "لبن", value: {}, evidence_count: 5 }] }, calls);
  const r = await loadPopular(sb, "u1", "EG", [], [], () => undefined, new Set());
  assertEquals(r?.stores.map((s) => s.store), ["Carrefour", "Noon"]);
  assert(calls.includes("user:u1"));
});

Deno.test("loadPopular: no traits falls back to the generic country order", async () => {
  const r = await loadPopular(fakeSb({ zad_popular_stores: STORES }), "u1", "EG", [], [], () => undefined, new Set());
  assertEquals(r?.stores.map((s) => s.store), ["Noon", "Carrefour"]);
});

Deno.test("loadPopular: nothing stored gives undefined", async () => {
  assertEquals(await loadPopular(fakeSb({}), "u1", "EG", [], [], () => undefined, new Set()), undefined);
});
