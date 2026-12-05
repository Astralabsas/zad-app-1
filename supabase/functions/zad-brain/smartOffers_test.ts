// بند ٤٩/٥٢: «عايز أشتري كذا»، السعر اللي دفعه، وضع الأطفال، وتركيا.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { commissionAmazonUrl } from "../_shared/commissionLinks.ts";
import { describeChatDeals } from "./chatDeals.ts";
import { dropRepeatSearchOffer, pickAuthor, shopOptions, webPriceLine } from "./chatShop.ts";
import { paidBefore } from "./ownPurchasePrice.ts";
import { intentToolHints } from "./specialists.ts";
import { freshContext, validateTool } from "./validators.ts";

const env = () => undefined;

Deno.test("«عايز أشتري كذا» asks for find_deals", () => {
  assert(intentToolHints("عايز أشتري خلاط").includes("find_deals"));
  assert(!intentToolHints("اشتريت خلاط").includes("find_deals"));
});

Deno.test("shop links: owner tag where it exists, local stores for Turkey, nothing invented elsewhere", () => {
  const eg = shopOptions("EG", "", "خلاط", [], env);
  assertEquals(eg.length, 1);
  assert(eg[0].affiliate);
  assertStringIncludes(eg[0].url, "amazon.eg");
  assertStringIncludes(eg[0].url, "tag=zad04-21");
  const tr = shopOptions("TR", "", "kahve", [], env);
  assertEquals(tr.map((o) => o.store), ["Amazon Türkiye", "Trendyol"]);
  assert(tr.every((o) => !o.affiliate && !o.url.includes("tag=")));
  assertEquals(shopOptions("KW", "", "خلاط", [], env), []);
  assertEquals(shopOptions("EG", "كارفور", "خلاط", [], env), []);
  assertEquals(shopOptions("EG", "", "", [], env), []);
});

Deno.test("the commission door keeps a Turkish store link for a Turkish customer only", () => {
  const url = "https://www.amazon.com.tr/s?k=kahve&tag=other-21";
  assertEquals(commissionAmazonUrl(url, { country: "TR", env }), "https://www.amazon.com.tr/s?k=kahve");
  assertStringIncludes(commissionAmazonUrl(url, { country: "EG", env }) ?? "", "amazon.eg");
});

const bill = (name: string, price: number, quantity = 1, currency = "EGP") => ({
  created_at: "2026-11-01T10:00:00Z",
  currency,
  lines: [{ name, price, quantity }],
});

Deno.test("a saving against the receipt is claimed only for the same pack and currency", () => {
  const same = paidBefore([bill("زيت عافية 1.5 لتر", 160, 2)], "زيت عافية 1.5 لتر", 70, "EGP");
  assertEquals([same?.price, same?.cheaper_by], [80, 10]);
  const other = paidBefore([bill("زيت عافية", 90)], "زيت عافية 1.5 لتر", 70, "EGP");
  assertEquals([other?.name, other?.cheaper_by], ["زيت عافية", null]);
  assertEquals(paidBefore([bill("زيت عافية 1.5 لتر", 80, 1, "SAR")], "زيت عافية 1.5 لتر", 70, "EGP"), null);
  assertEquals(paidBefore([bill("سكر", 40)], "زيت عافية 1.5 لتر", 70, "EGP"), null);
});

Deno.test("affiliate links come first, are never called cheapest, and the known price is shown", () => {
  const text = describeChatDeals({
    deals: [{ store: "كارفور", item_name: "خلاط", price: 500, currency: "EGP", source_kind: "web" }],
    codes: [],
    shop: shopOptions("EG", "", "خلاط", [], env),
    web: { name: "خلاط", store: null, price_low: 450, price_high: 600, currency: "EGP", sources: [{ url: "https://example.com/p" }] },
  }, "", "خلاط");
  assert(text.indexOf("amazon.eg") < text.indexOf("كارفور"));
  assertStringIncludes(text, "ماتقولش عليها «الأرخص»");
  assertStringIncludes(text, "450–600 EGP");
  assertEquals(webPriceLine({ name: "x", store: null, price_low: 1, price_high: 1, currency: "EGP", sources: [] }), null);
});

Deno.test("a video is shown with its author", () => {
  assertEquals(pickAuthor("https://www.tiktok.com/@chef.sara/video/1", "x"), "@chef.sara");
  assertEquals(pickAuthor("https://www.youtube.com/watch?v=abcdefg", "بنده"), "بنده");
});

Deno.test("«تحب أدوّرلك؟» is said once in a conversation", () => {
  const reply = "تمام. تحب أدوّرلك على سعره؟";
  assertEquals(dropRepeatSearchOffer(reply, "أهلا"), reply);
  assertEquals(dropRepeatSearchOffer(reply, "تحب أدورلك على خلاط؟"), "تمام.");
});

Deno.test("a child gets no purchase recommendations", async () => {
  const child = { family: { mine: { role: "child" } } };
  for (const tool of ["find_deals", "where_to_buy", "get_nearby_deals", "suggest_product"]) {
    const v = await validateTool(tool, { item_name: "لعبة" }, child, freshContext("kid"));
    assertEquals(v.ok, false, tool);
  }
});
