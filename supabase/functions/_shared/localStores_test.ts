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
  assertEquals(localStoreSearch("EG", "kahve"), []);
  assertEquals(localStoreSearch("SA", "kahve"), []);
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
