import { assert, assertEquals, assertFalse, assertLess, assertStringIncludes } from "jsr:@std/assert@1";
import { restockVerdict } from "../_shared/restockCycle.ts";
import type { OwnShopPrice, UsualBuy } from "./ownPurchasePrice.ts";
import type { JudgedRow } from "./restockJudge.ts";
import {
  buildPlanItems,
  computeItemQty,
  normalizePlanDays,
  orderPlanItems,
  pickBestPrice,
  type PlanItem,
  planSuggestion,
  type ShopPlan,
  shopPlanText,
  validWebPrice,
} from "./shopPlan.ts";
import type { WhereToBuy } from "./whereToBuy.ts";

const NOW = Date.parse("2026-12-29T12:00:00Z");
const daysAgo = (d: number) => new Date(NOW - d * 86_400_000).toISOString();

const judgeWith = (history: Record<string, string[]> = {}) => (row: JudgedRow) => {
  const name = String(row.item_name ?? "");
  const bought = [...(history[name] ?? []), ...(row.created_at ? [row.created_at] : [])];
  return restockVerdict({
    name,
    category: row.category,
    quantity: row.quantity,
    threshold: row.low_stock_threshold,
    restockMode: row.restock_mode,
    purchaseDays: bought,
    cycleOverride: row.restock_cycle_days,
  }, NOW);
};

const emptyWhere = (item: string): WhereToBuy => ({ item, typical: null, stores: [], deals: [] });

Deno.test("pantry and list judged together: due, canWait, more, family dedup, and skip occasional/not_restocked", () => {
  const pantry: JudgedRow[] = [
    // Empty -> due now
    { item_name: "عيش بلدي", quantity: 0, created_at: daysAgo(3) },
    // Bought 15 days ago, rice cycle 21 (dueAfterDays=18): not due today, WILL be due within 7 days (15+7=22 >= 18)
    { item_name: "رز مصري", quantity: 2, low_stock_threshold: 1, created_at: daysAgo(15) },
    // Oil bought 2 days ago, cycle 30 (dueAfterDays=27): NOT due within 7 days (2+7=9 < 27) -> canWait if on list
    { item_name: "زيت ذرة", quantity: 2, low_stock_threshold: 1, created_at: daysAgo(2) },
    // Product family dedup: water brand A fresh (bought 1 day ago, cycle 7, days=3 -> 1+3=4 < 5.95) & brand B empty -> still stocked!
    { item_name: "مياه صافي 1.5 لتر", quantity: 4, low_stock_threshold: 1, created_at: daysAgo(1) },
    { item_name: "مياه بركة 1.5 لتر", quantity: 0, low_stock_threshold: 1, created_at: daysAgo(10) },
    // Occasional -> skipped from pantry
    { item_name: "رنجة مدخنة", quantity: 0, restock_mode: "occasional", created_at: daysAgo(40) },
    // Cashier plastic bag -> not_restocked -> skipped
    { item_name: "كيس بلاستيك", quantity: 0, created_at: daysAgo(20) },
  ];
  const listed = [
    "زيت ذرة", // in pantry & fresh -> canWait
    "مياه داساني 1.5 لتر", // same family as fresh water in pantry -> canWait for 3 days
    "عيش بلدي", // duplicate of due pantry item -> appears once in low
    "تيشيرت قطن", // non-food clothes -> listed, ordered LAST
    "طماطم", // fresh food not in pantry -> listed, ordered early
  ];

  const sel = buildPlanItems(pantry, listed, ["رنجة مدخنة"], judgeWith(), 3);

  assertEquals(sel.canWait, ["زيت ذرة", "مياه داساني 1.5 لتر"]);
  const lowNames = sel.low.map((e) => e.name);
  const listedNames = sel.listed.map((e) => e.name);
  assert(lowNames.includes("عيش بلدي"));
  assertFalse(lowNames.includes("رنجة مدخنة"));
  assertFalse(lowNames.includes("كيس بلاستيك"));
  // Bread only appears once (deduped across pantry + list)
  assertEquals([...lowNames, ...listedNames].filter((n) => n === "عيش بلدي").length, 1);
  // Rice: 15 + 3 = 18 >= dueAfterDays(21) = 18 -> included in low!
  assert(lowNames.includes("رز مصري"));
  // Listed has tomatoes first, clothes last
  assertEquals(listedNames, ["طماطم", "تيشيرت قطن"]);
});

Deno.test("ordering puts medicines first (uncapped), shortest-cycle fresh food next, other food, household, clothes/non-food last", () => {
  const ordered = orderPlanItems([
    { name: "جزمة رياضي", cycleDays: 21 },
    { name: "مسحوق غسيل", cycleDays: 45 },
    { name: "زيت عباد الشمس", cycleDays: 30 },
    { name: "رز بسمتي", cycleDays: 21 },
    { name: "طماطم", cycleDays: 5 },
    { name: "لبن كامل", cycleDays: 4 },
    { name: "عيش فينو", cycleDays: 2 },
    { name: "شنطة ظهر", cycleDays: null },
  ]);
  assertEquals(ordered.map((x) => x.name), [
    "عيش فينو",
    "لبن كامل",
    "طماطم",
    "رز بسمتي",
    "زيت عباد الشمس",
    "مسحوق غسيل",
    "جزمة رياضي",
    "شنطة ظهر",
  ]);

  // 12 items -> top 10 detailed, 2 overflow to `more` (non-food pushed to overflow)
  const listed = [
    "موبايل شاحن", "تيشيرت", "مسحوق غسيل", "سكر", "شاي", "زيت ذرة", "مكرونة قلم",
    "رز مصري", "جبنة رومي", "فراخ", "طماطم", "عيش بلدي",
  ];
  const sel = buildPlanItems([], listed, [], judgeWith(), 7);
  assertEquals(sel.low.length + sel.listed.length, 10);
  assertEquals(sel.more, ["موبايل شاحن", "تيشيرت"]);
});

Deno.test("days normalization, receipt-based quantity, fresh cadence (no bulk), and unknown quantity never invented", () => {
  assertEquals(normalizePlanDays(undefined), 7);
  assertEquals(normalizePlanDays(0), 7);
  assertEquals(normalizePlanDays(14), 14);
  assertEquals(normalizePlanDays(90), 60);

  // Non-fresh item over 30 days with 14-day cycle -> round(30/14) = 2 trips -> 2 * 2 = 4 كيلو
  const riceUsual: UsualBuy = { quantity: 2, unit: "كيلو", samples: 3 };
  const riceQty = computeItemQty(riceUsual, 30, 14, false);
  assertEquals(riceQty.qty, { amount: 4, unit: "كيلو" });
  assertEquals(riceQty.qtyUnknown, false);
  assertEquals(riceQty.priceMultiplier, 2);

  // Fresh item (bread, cycle 2 days) over 7 days -> cadence, NOT bulk 4x
  const breadUsual: UsualBuy = { quantity: 1, unit: "كيس", samples: 4 };
  const breadQty = computeItemQty(breadUsual, 7, 2, true);
  assertEquals(breadQty.qty, { amount: 1, unit: "كيس", everyDays: 2, times: 4 });
  assertEquals(breadQty.qtyUnknown, false);
  assertEquals(breadQty.priceMultiplier, 4);

  // No receipt -> quantity is null & qtyUnknown true (never invented)
  const unknownQty = computeItemQty(null, 7, 21, false);
  assertEquals(unknownQty.qty, null);
  assertEquals(unknownQty.qtyUnknown, true);
  assertEquals(unknownQty.priceMultiplier, 1);

  const text = shopPlanText({
    medicines: [],
    low: [
      { name: "عيش بلدي", fresh: true, cycleDays: 2, cycleEstimated: false, qty: breadQty.qty, qtyUnknown: false },
      { name: "عدس أصفر", fresh: false, cycleDays: 21, cycleEstimated: true, qty: null, qtyUnknown: true },
    ],
    listed: [
      { name: "رز مصري", fresh: false, cycleDays: 14, cycleEstimated: false, qty: riceQty.qty, qtyUnknown: false },
    ],
    more: [],
    currency: "جنيه",
    near: [],
    pointHours: 1,
    days: 7,
  }, true);
  assertStringIncludes(text, "خطة مشتريات لـ7 أيام:");
  assertStringIncludes(text, "1 كيس كل يومين (4 مرات في 7 أيام عشان يفضل طازة)");
  assertStringIncludes(text, "الكمية مش معروفة من فواتيرك (تقدير: بيتجاب عادة كل 21 يوم)");
  assertStringIncludes(text, "الكمية 4 كيلو (يكفي حوالي 14 يوم، والمرة الجاية بعد 14 يوم)");

  // Singular / dual Arabic formatting for fresh cadence (`مرة` / `مرتين`)
  const cadenceText = shopPlanText({
    medicines: [],
    low: [
      { name: "لبن كامل", fresh: true, cycleDays: 4, cycleEstimated: false, qty: { amount: 1, unit: "لتر", everyDays: 4, times: 2 }, qtyUnknown: false },
      { name: "طماطم", fresh: true, cycleDays: 5, cycleEstimated: false, qty: { amount: 1, unit: "كيلو", everyDays: 5, times: 1 }, qtyUnknown: false },
    ],
    listed: [],
    more: [],
    currency: "جنيه",
    near: [],
    pointHours: 1,
    days: 7,
  }, true);
  assertStringIncludes(cadenceText, "1 لتر كل 4 أيام (مرتين في 7 أيام عشان يفضل طازة)");
  assertStringIncludes(cadenceText, "1 كيلو كل 5 أيام (مرة في 7 أيام عشان يفضل طازة)");
});

Deno.test("web price sanity checks reject wide ranges (>3x) and prices >3x or <1/3 of own price", () => {
  // Range top > 3x bottom -> invalid
  assertFalse(validWebPrice(20, 65, null));
  assert(validWebPrice(20, 60, null));
  // Own price reference = 100 -> valid in [33.34, 300]
  assert(validWebPrice(90, 120, 100));
  assert(validWebPrice(100, 300, 100));
  assertFalse(validWebPrice(100, 301, 100));
  assertFalse(validWebPrice(20, 30, 100));
  assertFalse(validWebPrice(0, 50, 100));
});

Deno.test("pickBestPrice compares own shop (with >45d staleness), offer, crowd, and valid web; respects comparable=false", () => {
  // 1) Own shop >45 days old gets "may have changed" and loses to cheaper valid offer
  const oldOwn: OwnShopPrice[] = [{
    shop: "ماركت البستان", name: "رز مصري 1 كيلو", unitPrice: 38, unit: "كيلو", packSize: "1 كيلو",
    at: daysAgo(52), comparable: true,
  }];
  const where: WhereToBuy = {
    item: "رز مصري",
    typical: 36,
    stores: [{ store: "سوق الأمل", days: 3, price: 36 }],
    deals: [{ store: "ماركت النخيل", item: "رز مصري 1 كيلو", price: 33, before: 40, until: "2027-01-05" }],
  };
  const picked = pickBestPrice({
    ownShops: oldOwn,
    before: { name: "رز مصري 1 كيلو", price: 38, at: daysAgo(52), cheaper_by: null },
    where,
    // Web price 150 > 38 * 3 = 114 -> ignored!
    web: { shop: "موقع تجريبي", low: 120, high: 150, at: daysAgo(1) },
    now: NOW,
  });
  assertEquals(picked.best?.shop, "ماركت النخيل");
  assertEquals(picked.best?.price, 33);
  assertEquals(picked.paid?.stale, true);
  assert(picked.offers.some((o) => o.shop === "ماركت البستان" && o.from.includes("ممكن يكون اتغيّر")));
  assertFalse(picked.offers.some((o) => o.shop === "موقع تجريبي"));

  // 2) Own shop is cheapest and recent -> wins over crowd & web
  const freshOwn: OwnShopPrice[] = [{
    shop: "بقالة السلام", name: "سكر 1 كيلو", unitPrice: 28, unit: "كيلو", packSize: "1 كيلو",
    at: daysAgo(10), comparable: true,
  }];
  const pickedOwn = pickBestPrice({
    ownShops: freshOwn,
    before: null,
    where: { item: "سكر", typical: 32, stores: [{ store: "سوق الأمل", days: 2, price: 32 }], deals: [] },
    web: { shop: "موقع تجريبي", low: 30, high: 34, at: daysAgo(1) },
    now: NOW,
  });
  assertEquals(pickedOwn.best?.shop, "بقالة السلام");
  assertEquals(pickedOwn.best?.price, 28);
  assertFalse(pickedOwn.best!.from.includes("ممكن يكون اتغيّر"));

  // 3) Incomparable own shops (comparable: false) -> never ranked against each other as cheapest; picks most recent
  const incomp: OwnShopPrice[] = [
    { shop: "محل أرخص بالعبوة الصغيرة", name: "جبنة", unitPrice: 15, unit: "قطعة", packSize: null, at: daysAgo(20), comparable: false },
    { shop: "محل أحدث بالكيلو", name: "جبنة", unitPrice: 140, unit: "كيلو", packSize: null, at: daysAgo(5), comparable: false },
  ];
  const pickedIncomp = pickBestPrice({ ownShops: incomp, before: null, where: emptyWhere("جبنة"), web: null, now: NOW });
  assertEquals(pickedIncomp.best?.shop, "محل أحدث بالكيلو");
  assertEquals(pickedIncomp.best?.comparable, false);
  const incompText = shopPlanText({
    medicines: [],
    low: [{ name: "جبنة", best: pickedIncomp.best }],
    listed: [],
    more: [],
    currency: "جنيه",
    near: [],
    pointHours: 1,
  }, true);
  assertFalse(incompText.includes("أرخص سعر أعرفه"));
  assertStringIncludes(incompText, "وحدات مختلفة");
});

Deno.test("closing 1-or-2-shop suggestion covers most items, totals known prices only, counts unpriced, and adds stock & bare notes", () => {
  const items: PlanItem[] = [
    {
      name: "رز",
      best: { shop: "ماركت الواحة", price: 35, from: "عرض" },
      offers: [
        { shop: "ماركت الواحة", price: 35, from: "عرض" },
        { shop: "سوق الربيع", price: 38, from: "من فواتير عملاء زاد" },
      ],
      priceMultiplier: 2, // 70
    },
    {
      name: "زيت",
      best: { shop: "ماركت الواحة", price: 80, from: "عرض" },
      offers: [{ shop: "ماركت الواحة", price: 80, from: "عرض" }],
      priceMultiplier: 1, // 80
    },
    {
      name: "جبنة",
      best: { shop: "سوق الربيع", price: 50, from: "من فاتورتك يوم 2026-12-20" },
      offers: [{ shop: "سوق الربيع", price: 50, from: "من فاتورتك يوم 2026-12-20" }],
      priceMultiplier: 1, // 50
    },
    { name: "ملح", best: null },
    { name: "كمون", best: null },
  ];

  const sug = planSuggestion(items);
  assertEquals(sug.stops.length, 2);
  assertEquals(sug.stops[0].shop, "ماركت الواحة");
  assertEquals(sug.stops[0].items, ["رز", "زيت"]);
  assertEquals(sug.stops[1].shop, "سوق الربيع");
  // Shop #2 only lists remaining uncovered item ("جبنة"), NOT "رز" again
  assertEquals(sug.stops[1].items, ["جبنة"]);
  assertEquals(sug.knownTotal, 200);
  assertEquals(sug.pricedCount, 3);
  assertEquals(sug.unpricedCount, 2);

  const text = shopPlanText({
    medicines: ["دواء تجريبي"],
    low: items.slice(0, 3),
    listed: items.slice(3),
    more: [],
    canWait: ["شاي أحمر"],
    currency: "جنيه",
    near: [],
    pointHours: 2,
    days: 7,
    bare: true,
  }, true);
  assertStringIncludes(text, "لو مشوار واحد: ماركت الواحة، فيه 2 من 5");
  assertStringIncludes(text, "ولو مشوار تاني: سوق الربيع (جبنة)");
  assertStringIncludes(text, "إجمالي الأسعار المعروفة حوالي 200 جنيه (وصنفين من غير سعر)");
  assertStringIncludes(text, "ملحوظة: توفر الأصناف في المحلات النهارده مش معروف عندي.");
  assertStringIncludes(text, "على القايمة بس لسه في البيت ويستنى: شاي أحمر.");
  assertStringIncludes(text, "ولو قصدك خطة تانية، تقدر تسألني عن خطة اليوم أو بكرة أو خطة الميزانية.");
});

Deno.test("telegram output stays strictly under 3000 characters even with 25+ items and never drops medicines", () => {
  const longItems: PlanItem[] = Array.from({ length: 22 }, (_, i) => ({
    name: `صنف تجريبي طويل رقم ${i + 1} عبوة عائلية فاخرة`,
    best: {
      shop: `سوبر ماركت الفجر الكبير فرع المنطقة ${i % 3 + 1}`,
      price: 45 + i,
      from: "عرض لحد 2027-01-15",
      what: `صنف تجريبي طويل رقم ${i + 1} وزن 2 كيلو`,
    },
    paid: { price: 50 + i, at: "2026-10-01T10:00:00Z", stale: true },
    cycleDays: 7,
    cycleEstimated: true,
    qty: { amount: 2, unit: "كيلو" },
    qtyUnknown: false,
    priceMultiplier: 1,
  }));

  const p: ShopPlan = {
    medicines: ["دواء الضغط أ", "دواء السكر ب", "دواء القلب ج"],
    low: longItems.slice(0, 12),
    listed: longItems.slice(12),
    more: Array.from({ length: 15 }, (_, i) => `صنف إضافي رقم ${i + 1}`),
    canWait: Array.from({ length: 12 }, (_, i) => `صنف متوفر رقم ${i + 1}`),
    currency: "جنيه",
    near: Array.from({ length: 6 }, (_, i) => ({ name: `سوبر ماركت قريب رقم ${i + 1}`, distance_meters: 250 * (i + 1) })),
    pointHours: 3,
    days: 14,
    bare: true,
  };

  const text = shopPlanText(p, true);
  assertLess(text.length, 3000);
  assert(text.startsWith("الأول الدوا، قرب يخلص أو خلص: دواء الضغط أ، دواء السكر ب، دواء القلب ج."));
});

Deno.test("the total counts the quantity: two bags at 10 for three trips is 60, and 500 g of an offer is one pack", () => {
  const own = { shop: "محل الورد", price: 10, from: "من فاتورتك يوم 2027-01-01", unit: "كيس" };
  assertEquals(planSuggestion([{ name: "عيش", best: own, offers: [own], qty: { amount: 2, unit: "كيس", everyDays: 2, times: 3 }, priceMultiplier: 3 }]).knownTotal, 60);
  const offer = { shop: "محل الورد", price: 90, from: "عرض" };
  assertEquals(planSuggestion([{ name: "جبنة", best: offer, offers: [offer], qty: { amount: 500, unit: "جم" }, priceMultiplier: 1 }]).knownTotal, 90);
});
