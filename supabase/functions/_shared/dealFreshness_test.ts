import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { acceptOffer, acceptStoredDeal, isTrustedDealUrl } from "./dealFreshness.ts";
import { readStoreDeals } from "../zad-core-intelligence/liveDeals.ts";

const now = new Date("2026-12-02T12:00:00Z");
const store = "https://www.carrefouregypt.com/mafegy/ar/offers";

Deno.test("the live KFC row: a menu site, no validity date, never reaches a customer", () => {
  const kfc = { item_name: "بطاطس زنجر", source_kind: "search", source_url: "https://arabicmenu.net/kfc-egypt-menu", valid_until: null };
  assertEquals(acceptStoredDeal(kfc, now), false);
  for (const url of ["https://menuegypt.net/kfc-menu", "https://egmenus.com/kfc", "https://ksarestaurantmenus.com/2025/03/albaik-menu-ksa.html"]) {
    assertEquals(acceptStoredDeal({ ...kfc, source_url: url }, now), false, url);
  }
  const read = readStoreDeals({ deals: [{ item: "بطاطس زنجر", price: 13, currency: "EGP", source: 1 }] },
    [{ title: "منيو كنتاكي مصر", url: kfc.source_url, snippet: "بطاطس زنجر 13 جنيه" }], "EGP", now);
  assertEquals(read, []);
});

Deno.test("an old year in the title, the text or the URL rejects, even from a trusted store", () => {
  assertEquals(acceptOffer({ texts: ["عروض كارفور 2024"], url: store }, now), false);
  assertEquals(acceptOffer({ texts: ["عروض كارفور ٢٠٢٤"], url: store }, now), false);
  assertEquals(acceptOffer({ texts: ["Offers December 2025"], url: store, validUntil: "2026-12-30" }, now), false);
  assertEquals(acceptOffer({ url: "https://www.carrefouregypt.com/2025/03/offers.html" }, now), false);
  // «السنة» من [now] مش مكتوبة في الكود.
  assertEquals(acceptOffer({ texts: ["عروض 2026"], url: store }, now), true);
  assertEquals(acceptOffer({ texts: ["عروض 2026"], url: store }, new Date("2027-01-05T00:00:00Z")), false);
});

Deno.test("a price or a weight that looks like a year is not a year", () => {
  for (const text of ["ثلاجة بسعر 2024", "غسالة 2024 جنيه", "تلفزيون ٢٠٢٤ ج.م", "TV EGP 2024", "مكنسة 2000 وات", "TV 2024.50 SAR"]) {
    assertEquals(acceptOffer({ texts: [text], url: store }, now), true, text);
  }
  assertEquals(acceptOffer({ texts: ["Big sale 2024"], url: store }, now), false);
  assertEquals(acceptOffer({ texts: ["أسعار 2024"], url: store }, now), false);
});

Deno.test("published more than thirty days ago is stale", () => {
  assertEquals(acceptOffer({ url: store, published: "Mon, 19 Oct 2026 10:00:00 GMT" }, now), false);
  assertEquals(acceptOffer({ url: store, published: "2026-11-20T10:00:00Z" }, now), true);
  assertEquals(acceptOffer({ url: store, published: "2026-10-30T10:00:00Z", validUntil: "2026-12-30" }, now), false);
});

Deno.test("without a current date only a store, an app, a flyer or a partner passes", () => {
  const row = { item_name: "زيت", source_kind: "search", source_url: "https://blog.example/offers", valid_until: null };
  assertEquals(acceptStoredDeal(row, now), false);
  assertEquals(acceptStoredDeal({ ...row, valid_until: "2026-12-02T23:59:59+00:00" }, now), true);
  assertEquals(acceptStoredDeal({ ...row, valid_until: "2026-12-01T23:59:59+00:00", source_url: store }, now), false);
  assertEquals(acceptStoredDeal({ ...row, source_url: store }, now), true);
  assertEquals(acceptStoredDeal({ ...row, source_kind: "youtube", source_url: "https://www.youtube.com/watch?v=abc123XYZ" }, now), false);
  for (const kind of ["flyer", "partner", "instagram", "receipt"]) assertEquals(acceptStoredDeal({ ...row, source_kind: kind }, now), true, kind);
  assertEquals(isTrustedDealUrl("https://www.talabat.com/egypt/offers"), true);
  assertEquals(isTrustedDealUrl("https://evil-talabat.com/x"), false);
  assertEquals(isTrustedDealUrl("http://www.talabat.com/x"), false);
});

Deno.test("the owner's official delivery and supermarket domains are trusted", () => {
  for (const d of ["ananinja.com", "ninja.sa", "keeta.com", "mykeeta.com", "hungerstation.com", "mrsool.co", "talabat.com", "elmenus.com", "jahez.net", "toyou.io",
    "amazon.sa", "amazon.eg", "noon.com", "shein.com", "carrefourksa.com", "carrefouregypt.com", "panda.com.sa", "danube.sa", "tamimimarkets.com",
    "luluhypermarket.com", "spinneys-egypt.com", "kazyon.com", "btech.com", "jarir.com", "extra.com"]) {
    if (!isTrustedDealUrl(`https://www.${d}/offer`)) throw new Error(`not trusted: ${d}`);
  }
});
