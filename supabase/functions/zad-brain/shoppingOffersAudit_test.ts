import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { declinedNow, dropRepeatSearchOffer, offeredIn, shopOptions, webPriceLine } from "./chatShop.ts";
import { BUY_TALK_INTENT, QUIET_REASON_INTENT } from "./quietBuyTools.ts";
import { describeWhereToBuy, whereToBuy } from "./whereToBuy.ts";

const NOW = Date.parse("2026-11-06T12:00:00Z");
const ago = (d: number) => new Date(NOW - d * 86_400_000).toISOString();
const env = () => undefined;

Deno.test("whereToBuy drops expired deals from earlier days or earlier today", () => {
  const w = whereToBuy("زيت عباد", [], [
    { store: "سوق النور", item_name: "زيت عباد 1 لتر", price: 85, valid_until: "2026-11-05" },
    { store: "سوق البدر", item_name: "زيت عباد 1 لتر", price: 80, valid_until: "2026-11-05T23:59:59Z" },
    { store: "سوق الهدى", item_name: "زيت عباد 1 لتر", price: 82, valid_until: "2026-11-06T08:00:00Z" },
    { store: "سوق السلام", item_name: "زيت عباد 1 لتر", price: 95, valid_until: "2026-11-06T00:00:00Z" },
    { store: "سوق الفجر", item_name: "زيت عباد 1 لتر", price: 99, price_before: 120, valid_until: "2026-11-10" },
  ], NOW);
  assertEquals(w.deals.map((d) => d.store), ["سوق السلام", "سوق الفجر"]);
  const text = describeWhereToBuy(w, "EGP");
  assert(!text.includes("سوق النور"));
  assert(!text.includes("سوق البدر"));
  assert(!text.includes("سوق الهدى"));
  assertStringIncludes(text, "سوق السلام");
});

Deno.test("whereToBuy hides outlier store price instead of ranking it cheapest", () => {
  const reports = [
    { item_name: "زيت عباد 1 لتر", store_name: "متجر الفجر", price: 110, timestamp: ago(2), user_id: "u1", location: "مدينة النور" },
    { item_name: "زيت عباد 1 لتر", store_name: "متجر الندى", price: 120, timestamp: ago(3), user_id: "u2", location: "مدينة النور" },
    { item_name: "زيت عباد 1 لتر", store_name: "متجر الربيع", price: 130, timestamp: ago(1), user_id: "u3", location: "مدينة النور" },
    { item_name: "زيت عباد 1 لتر", store_name: "متجر القمر", price: 5, timestamp: ago(1), user_id: "u4", location: "مدينة النور" },
  ];
  const w = whereToBuy("زيت عباد", reports, [], NOW, new Map(), "مدينة النور");
  assertEquals(w.typical, 120);
  assertEquals(w.stores[0].store, "متجر الفجر");
  assertEquals(w.stores[0].price, 110);
  const outlier = w.stores.find((s) => s.store === "متجر القمر");
  assertEquals(outlier?.price, null);
  assert(!describeWhereToBuy(w, "EGP").includes("بـ5 EGP"));
});

Deno.test("shopOptions honors requested store and does not substitute another shop", () => {
  assertEquals(shopOptions("EG", "نون", "خلاط", [], env), []);
  assertEquals(shopOptions("EG", "جوميا", "خلاط", [], env), []);
  assertEquals(shopOptions("EG", "أمازون", "خلاط", [], env).map((o) => o.store), ["Amazon"]);
  assertEquals(shopOptions("TR", "ترنديول", "kahve", [], env).map((o) => o.store), ["Trendyol"]);
  assertEquals(shopOptions("TR", "نون", "kahve", [], env), []);
});

Deno.test("webPriceLine includes stored date when present and rejects non-finite prices", () => {
  const line = webPriceLine({
    name: "خلاط", store: "متجر النور", price_low: 450, price_high: 600, currency: "EGP",
    sources: [{ url: "https://example.com/p" }], found_at: "2026-11-05T10:00:00Z",
  });
  assert(line !== null);
  assertStringIncludes(line, "يوم 2026-11-05");
  assertStringIncludes(line, "https://example.com/p");
  assertEquals(webPriceLine({
    name: "خلاط", store: null, price_low: Infinity, price_high: Infinity, currency: "EGP",
    sources: [{ url: "https://example.com/p" }],
  }), null);
});

Deno.test("chatShop catches Gulf offer phrasing and declines without catching near-misses", () => {
  assertEquals(offeredIn("تبغاني أدورلك على خلاط؟"), ["search"]);
  assertEquals(offeredIn("دورت على السعر ومالقيتوش"), []);
  assertEquals(dropRepeatSearchOffer("تمام. تبغاني أدورلك على خلاط؟", "تبغاني أدورلك على سعره؟"), "تمام.");
  assertEquals(declinedNow("لا، ما أبي", "تحب أدورلك على خلاط؟"), ["search"]);
  assertEquals(declinedNow("لأ، ما أبغى", "تحب أرشحلك مطعم؟"), ["outing"]);
  assertEquals(declinedNow("لا، عايز خلاط تاني", "تحب أدورلك على خلاط؟"), []);
});

Deno.test("quietBuyTools matches Egyptian and Gulf buy-talk and rejects past/near-miss sentences", () => {
  for (const m of [
    "أبي أشتري جوال جديد", "ابي اشتري سماعة", "نبي نشتري ثلاجة", "نبغى نشتري فرن",
    "عايزة أشتري غسالة", "عاوزة أجيب خلاط", "ناوية أشتري شاشة",
    "الساعة دي تستاهل؟", "الشنطة دي غالية؟", "أقدر أشتريه؟",
  ]) {
    assert(BUY_TALK_INTENT.test(m), `expected match: ${m}`);
  }
  for (const m of [
    "هل اشتريت اللبن؟", "هل اشترى أخوك الخبز؟", "اشتريت غسالة ولا لأ؟",
    "اشتريت اللبن؟", "ممكن تشغالي الغسالة؟", "هل اشتريتي السكر؟",
  ]) {
    assert(!BUY_TALK_INTENT.test(m), `must not match: ${m}`);
  }
  assert(QUIET_REASON_INTENT.test("ليش ما قلتلي عن الفاتورة"));
  assert(!QUIET_REASON_INTENT.test("ليش الجو حر النهارده؟"));
});
