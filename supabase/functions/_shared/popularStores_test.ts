import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  categoryOf, popularStoreLinks, type PopularStoreRow, rankStores, rankTrending, tasteWeights,
} from "./popularStores.ts";

const store = (key: string, category: string, rank: number, url = `https://www.${key}.example.com/`, net: string | null = null): PopularStoreRow =>
  ({ country: "EG", store_key: key, name: key, url, category, affiliate_network: net, rank });
const STORES = [store("amazon", "general", 1), store("noon", "general", 2), store("shein", "fashion_home", 3), store("carrefour", "grocery", 4), store("talabat", "food", 5)];
const keys = (r: { store_key: string }[]) => r.map((s) => s.store_key);

Deno.test("no traits: generic country order", () => {
  const w = tasteWeights([], []);
  assertEquals(w.size, 0);
  assertEquals(keys(rankStores(STORES, w)), ["amazon", "noon", "shein", "carrefour", "talabat"]);
});

Deno.test("grocery-heavy customer sees Carrefour first", () => {
  const w = tasteWeights([{ trait: "consumption", key: "لبن", value: { item: "لبن" }, evidence_count: 6 }], []);
  assertEquals(keys(rankStores(STORES, w))[0], "carrefour");
});

Deno.test("evidence below 3 and staple traits are ignored", () => {
  const w = tasteWeights([
    { trait: "consumption", key: "فستان", value: {}, evidence_count: 2 },
    { trait: "staple", key: "لبن", value: {}, evidence_count: 9 },
  ]);
  assertEquals(w.size, 0);
});

Deno.test("health text never shapes taste", () => {
  assertEquals(categoryOf("انسولين"), null);
  assertEquals(tasteWeights([{ trait: "consumption", key: "دوا السكر", value: { item: "دواء" }, evidence_count: 9 }]).size, 0);
});

Deno.test("pantry needs lift grocery", () => {
  const w = tasteWeights([], ["أرز", "زيت"]);
  assertEquals(keys(rankStores(STORES, w))[0], "carrefour");
});

Deno.test("trending: filtered to taste + general, falls back to all when nothing fits", () => {
  const t = (handle: string, category: string, rank: number) =>
    ({ country: "EG", source: "tiktok", kind: "hashtag", handle, name: handle, url: "https://x.example.com/", category, rank, score: 1 });
  const rows = [t("a", "electronics", 1), t("b", "fashion_home", 2), t("c", "general", 3)];
  const fashion = tasteWeights([{ trait: "spend_pattern", key: "ملابس", value: {}, evidence_count: 5 }]);
  assertEquals(rankTrending(rows, fashion).map((r) => r.handle), ["b", "c"]);
  const beauty = tasteWeights([{ trait: "spend_pattern", key: "مكياج", value: {}, evidence_count: 5 }]);
  assertEquals(rankTrending([t("a", "electronics", 1)], beauty).map((r) => r.handle), ["a"]);
  assertEquals(rankTrending(rows, new Map()).map((r) => r.handle), ["a", "b", "c"]);
});

Deno.test("links go through the commission gate", () => {
  const env = (n: string) => (n === "ZAD_AMAZON_EG_TAG" ? "owner-21" : undefined);
  const stores = [store("amazon", "general", 1, "https://www.amazon.eg/"), store("shein", "fashion_home", 2, "https://www.shein.com/", "shein"), store("noon", "general", 3, "https://www.noon.com/egypt-en/")];
  const none = popularStoreLinks(stores, [], "EG", env);
  assertEquals(none.map((l) => l.store), ["amazon", "noon"]); // SHEIN without an approved offer is dropped
  assert(none[0].url.includes("tag=owner-21"));
  assertEquals(none[1].url, "https://www.noon.com/egypt-en/");
  const offer = "https://onelink.shein.com/60/abc123";
  const withOffer = popularStoreLinks(stores, [{ affiliate_url: offer }], "EG", env);
  assertEquals(withOffer.find((l) => l.store === "shein")?.url, offer);
});
