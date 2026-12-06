import { assertEquals } from "jsr:@std/assert@1";
import { localStoreSearch } from "./localStores.ts";

Deno.test("TR returns Amazon Türkiye then Trendyol search links", () => {
  assertEquals(localStoreSearch("TR", "kahve"), [
    { store: "Amazon Türkiye", url: "https://www.amazon.com.tr/s?k=kahve" },
    { store: "Trendyol", url: "https://www.trendyol.com/sr?q=kahve" },
  ]);
});

Deno.test("country code is case-insensitive", () => {
  assertEquals(localStoreSearch("tr", "kahve"), localStoreSearch("TR", "kahve"));
  assertEquals(localStoreSearch("Tr", "kahve").length, 2);
});

Deno.test("other countries and missing country return nothing", () => {
  // مصر والسعودية على لينك أمازون بتاج المالك، مش هنا.
  assertEquals(localStoreSearch("EG", "kahve"), []);
  assertEquals(localStoreSearch("SA", "kahve"), []);
  assertEquals(localStoreSearch("US", "kahve"), []);
  assertEquals(localStoreSearch(null, "kahve"), []);
  assertEquals(localStoreSearch(undefined, "kahve"), []);
});

Deno.test("blank or empty term returns nothing", () => {
  assertEquals(localStoreSearch("TR", ""), []);
  assertEquals(localStoreSearch("TR", "   "), []);
});

Deno.test("Turkish and Arabic characters are percent-encoded", () => {
  assertEquals(localStoreSearch("TR", "çamaşır makinesi")[0].url,
    "https://www.amazon.com.tr/s?k=%C3%A7ama%C5%9F%C4%B1r%20makinesi");
  assertEquals(localStoreSearch("TR", "شاي")[1].url,
    "https://www.trendyol.com/sr?q=%D8%B4%D8%A7%D9%8A");
});

Deno.test("output never carries an affiliate tag parameter", () => {
  const out = JSON.stringify(localStoreSearch("TR", "kahve tag=x"));
  assertEquals(out.includes("tag="), false);
});

Deno.test("UAE and the Maghreb get their well-known stores' search links", () => {
  assertEquals(localStoreSearch("AE", "شاي"), [
    { store: "Amazon.ae", url: "https://www.amazon.ae/s?k=%D8%B4%D8%A7%D9%8A" },
    { store: "Noon", url: "https://www.noon.com/uae-en/search/?q=%D8%B4%D8%A7%D9%8A" },
  ]);
  assertEquals(localStoreSearch("ma", "tea"), [{ store: "Jumia", url: "https://www.jumia.ma/catalog/?q=tea" }]);
  assertEquals(localStoreSearch("DZ", "tea")[0].url, "https://www.jumia.dz/catalog/?q=tea");
  assertEquals(localStoreSearch("TN", "tea")[0].url, "https://www.jumia.com.tn/catalog/?q=tea");
});

Deno.test("every link is https on a fixed host, with only the search term as a parameter", () => {
  for (const cc of ["TR", "AE", "MA", "DZ", "TN"]) {
    for (const l of localStoreSearch(cc, "a b&tag=x")) {
      const u = new URL(l.url);
      assertEquals(u.protocol, "https:");
      assertEquals([...u.searchParams.keys()].length, 1);
      assertEquals(u.searchParams.get("k") ?? u.searchParams.get("q"), "a b&tag=x");
    }
  }
});
