import { assert, assertEquals, assertFalse, assertLess, assertStringIncludes } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { priorCycleDays, restockVerdict } from "../_shared/restockCycle.ts";
import { type OwnShopPrice, ownShopPrices, unweighedPaid, type UsualBuy, usualBuy } from "./ownPurchasePrice.ts";
import { buysAgain, type JudgedRow } from "./restockJudge.ts";
import {
  buildPlanItems,
  computeItemQty,
  isFreshFood,
  loadWhere,
  normalizePlanDays,
  orderPlanItems,
  pickBestPrice,
  type PlanItem,
  planSuggestion,
  type ShopPlan,
  shopPlanText,
  shownMedicine,
  validWebPrice,
} from "./shopPlan.ts";
import type { WhereToBuy } from "./whereToBuy.ts";

const NOW = Date.parse("2026-12-29T12:00:00Z");
const daysAgo = (d: number) => new Date(NOW - d * 86_400_000).toISOString();

const judgeWith = (history: Record<string, string[]> = {}) => (row: JudgedRow) => {
  const name = String(row.item_name ?? "");
  const bought = [...(history[name] ?? []), ...(row.created_at ? [row.created_at] : [])];
  const times = new Set(bought.map((d) => d.slice(0, 10))).size;
  return { ...restockVerdict({
    name,
    category: row.category,
    quantity: row.quantity,
    threshold: row.low_stock_threshold,
    restockMode: row.restock_mode,
    purchaseDays: bought,
    cycleOverride: row.restock_cycle_days,
  }, NOW), times };
};

const row = (item_name: string, quantity: number): JudgedRow => ({ item_name, quantity });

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

  // 22 items -> 20 detailed, 2 overflow to `more` (non-food pushed to overflow)
  const listed = [
    "موبايل شاحن", "تيشيرت", "مسحوق غسيل", "سكر", "شاي", "زيت ذرة", "مكرونة قلم",
    "رز مصري", "جبنة رومي", "فراخ", "طماطم", "عيش بلدي",
    "ملح", "دقيق", "عدس", "فول", "خيار", "بصل", "جزر", "موز", "بيض", "زبادي",
  ];
  const sel = buildPlanItems([], listed, [], judgeWith(), 7);
  assertEquals(sel.low.length + sel.listed.length, 20);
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
  assertStringIncludes(text, "مشتريات البيت لـ7 أيام:");
  assertStringIncludes(text, "عيش بلدي: كيس واحد كل يومين");
  assertStringIncludes(text, "• عدس أصفر: الكمية مش معروفة من فواتيرك");
  assertStringIncludes(text, "• رز مصري: 4 كيلو");

  // The cadence of fresh food stays on its line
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
  assertStringIncludes(cadenceText, "1 لتر كل 4 أيام");
  assertStringIncludes(cadenceText, "كيلو كل 5 أيام");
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
  assertStringIncludes(text, "المعروف سعره 3، بحوالي 200 جنيه.");
  assertStringIncludes(text, "من ماركت الواحة، حوالي 150 جنيه:\n• رز: بـ35 (عرض)\n• زيت: بـ80 (عرض)");
  assertStringIncludes(text, "من سوق الربيع، حوالي 50 جنيه:\n• جبنة: بـ50 (فاتورتك 20/12)");
  assertStringIncludes(text, "مش عارف سعرهم:\n• ملح\n• كمون");
  assertStringIncludes(text, "توفر الأصناف في المحلات النهارده مش معروف عندي.");
  assertStringIncludes(text, "لسه في البيت ويستنى: شاي أحمر.");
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
  assertStringIncludes(text, "الأول الدوا، قرب يخلص أو خلص: دواء الضغط أ، دواء السكر ب، دواء القلب ج.");
  for (const name of [...p.low, ...p.listed].map((i) => i.name).concat(p.more)) assertStringIncludes(text, name);
});

Deno.test("the total counts the quantity: two bags at 10 for three trips is 60, and 500 g of an offer is one pack", () => {
  const own = { shop: "محل الورد", price: 10, from: "من فاتورتك يوم 2027-01-01", unit: "كيس" };
  assertEquals(planSuggestion([{ name: "عيش", best: own, offers: [own], qty: { amount: 2, unit: "كيس", everyDays: 2, times: 3 }, priceMultiplier: 3 }]).knownTotal, 60);
  const offer = { shop: "محل الورد", price: 90, from: "عرض" };
  assertEquals(planSuggestion([{ name: "جبنة", best: offer, offers: [offer], qty: { amount: 500, unit: "جم" }, priceMultiplier: 1 }]).knownTotal, 90);
});

Deno.test("a word inside another word is not that item", () => {
  for (const name of ["كمون بلدي", "بنطلون جينز", "كرز", "زيتون"]) assertEquals(priorCycleDays(name), 21, name);
  assertEquals(priorCycleDays("موز بلدي"), 5);
  assertEquals(priorCycleDays("سمن بلدي"), 30);
  assertEquals(priorCycleDays("بلدي"), 2);
  assertEquals(priorCycleDays("العيش"), 2);
  assertEquals(priorCycleDays("بيضة"), 7);
  assertFalse(isFreshFood("كمون بلدي"));
  assertFalse(isFreshFood("بنطلون"));
  assert(isFreshFood("موز بلدي"));
});

Deno.test("counted things are bought whole, weights keep quarters", () => {
  const amount = (quantity: number, unit: string | null) => computeItemQty({ quantity, unit, samples: 2 }, 7, 7, false).qty?.amount;
  assertEquals(amount(1.5, null), 2);
  assertEquals(amount(2.2, "علبة"), 3);
  assertEquals(amount(1.6, "كيلو"), 1.5);
  assertEquals(amount(0.8, "لتر"), 0.75);
});

Deno.test("bread kinds with no rhythm of their own are one line, a kind the house buys keeps its own", () => {
  const names = (sel: ReturnType<typeof buildPlanItems>) => [...sel.low, ...sel.listed].map((e) => [e.name, e.alts ?? []]);
  assertEquals(names(buildPlanItems([], ["عيش بلدي", "فينو", "توست"], [], judgeWith(), 7)), [["عيش بلدي", ["فينو", "توست"]]]);
  const own = buildPlanItems([row("توست", 0)], ["عيش بلدي", "فينو"], [], judgeWith({ "توست": [daysAgo(9)] }), 7);
  assertEquals(names(own).map((x) => x[0]).sort(), ["توست", "عيش بلدي"]);
});

Deno.test("over twenty, what is on the list or ran out goes first and the rest are all named", () => {
  const items = ["ملح", "دقيق", "عدس", "فول", "خيار", "بصل", "جزر", "موز", "بيض", "زبادي", "رز", "سكر", "شاي", "زيت", "فراخ", "طماطم",
    "جبنة", "مكرونة", "عسل", "تفاح", "مسحوق غسيل", "صابون"];
  const sel = buildPlanItems([], items, [], judgeWith(), 7);
  assertEquals(sel.more, ["مسحوق غسيل", "صابون"]);
  assertEquals(sel.counts, { out: 0, due: 0, listed: 22 });
});

Deno.test("in a long list the line goes to what the home rebuys, its basics and what a person asked for", () => {
  const snacks = Array.from({ length: 24 }, (_, i) => `سناك نوع ${"أبتثجحخدذرزسشصضطظعغفقكلم"[i]}`);
  const history = { "حلوى الجيران": [daysAgo(9), daysAgo(20), daysAgo(41)] };
  const pantry = [...snacks, "حلوى الجيران"].map((n) => row(n, 0));
  const sel = buildPlanItems(pantry, [...snacks, "طماطم", "حلوى الجيران", "شمعة تورتة"], [], judgeWith(history), 7, { asked: ["شمعة تورتة"] });
  const shown = [...sel.low, ...sel.listed].map((e) => e.name);
  for (const n of ["طماطم", "حلوى الجيران", "شمعة تورتة"]) assert(shown.includes(n), n);
  assertEquals(shown.length + sel.more.length, 27);
});

Deno.test("one purchase of something that is not a basic is not a need, two are", () => {
  const judge = judgeWith({ "كستناء مقشرة": [daysAgo(60)], "حلوى الجيران": [daysAgo(60), daysAgo(80)] });
  const again = (r: JudgedRow) => buysAgain(r, judge(r));
  assertFalse(again(row("كستناء مقشرة", 0)));
  assert(again(row("حلوى الجيران", 0)));
  assert(again(row("لبن", 0)));
  assert(again({ ...row("كستناء مقشرة", 0), restock_mode: "staple" }));
  assert(again({ ...row("كستناء مقشرة", 0), restock_cycle_days: 30 }));
  assertFalse(again(row("جبنة نوع مستورد من محل بعيد، 250 جرام", 0)));
  const sel = buildPlanItems([{ ...row("كستناء مقشرة", 0), category: "البقالة" }, row("لبن", 0)], [], [], judge, 7);
  assertEquals([...sel.low, ...sel.listed].map((e) => e.name), ["لبن"]);
});

Deno.test("لبن and حليب are one line in Egypt only", () => {
  const names = (milkIsOne: boolean) => buildPlanItems([], ["لبن", "حليب"], [], judgeWith(), 7, { milkIsOne }).listed.map((e) => [e.name, e.alts]);
  assertEquals(names(true), [["لبن", ["حليب"]]]);
  assertEquals(names(false).length, 2);
});

Deno.test("a long rest is grouped by kind, and the head says how many were left out of the lines", () => {
  const more = ["موز", "خيار", "كوسة", "رز", "سكر", "شاي", "صابون", "شامبو", "تيشيرت قطن"];
  const text = shopPlanText(house([{ name: "لبن" }], { more }), true);
  assertStringIncludes(text, "أهم صنف واحد للبيت لـ7 أيام، من 10 أصناف ناقصين أو على القايمة.");
  assertStringIncludes(text, "وباقي القايمة (9):\n• طازة: موز، خيار، كوسة\n• بقالة وخزين: رز، سكر، شاي\n• نضافة وعناية: صابون، شامبو\n• حاجات تانية: تيشيرت قطن");
});

Deno.test("a price read from another name says that name", () => {
  const text = shopPlanText(house([{ name: "توست أسمر", paid: { price: 20, at: "2026-12-20T10:00:00Z", what: "عيش" } }]), true);
  assertStringIncludes(text, "آخر مرة اتدفع في «عيش» 20 جنيه يوم 20/12");
});

Deno.test("stock that is only due by its cycle is not counted as run out", () => {
  const sel = buildPlanItems([row("سكر", 1), row("ملح", 0)], [], [], judgeWith({ "سكر": [daysAgo(28)] }), 7);
  assertEquals(sel.counts, { out: 1, due: 1, listed: 0 });
});

Deno.test("a weighed receipt beats a piece one, and a lump with no weight is never a unit price", () => {
  const paid = (lines: unknown[]) => [{ lines, created_at: daysAgo(3), currency: "EGP", shop: "خضار البركة" }];
  const mixed = paid([{ name: "جبنة", quantity: 500, unit: "جم", price: 90 }, { name: "جبنة", price: 15 }]);
  assertEquals(ownShopPrices(mixed, "جبنة", "EGP").map((o) => [o.unitPrice, o.unit]), [[180, "كيلو"]]);
  assertEquals(usualBuy(mixed, "جبنة"), { quantity: 0.5, unit: "كيلو", samples: 1 });
  const lump = paid([{ name: "طماطم", quantity: 1, price: 37 }]);
  assertEquals(ownShopPrices(lump, "طماطم", "EGP"), []);
  assertEquals(usualBuy(lump, "طماطم"), null);
  assertEquals(unweighedPaid(lump, "طماطم", "EGP")?.price, 37);
  const text = shopPlanText(house([{ name: "طماطم", qtyUnknown: true, lump: { price: 37, at: "2026-12-20T10:00:00Z" } }]), true);
  assertStringIncludes(text, "آخر مرة دفعت 37 جنيه من غير وزن في الفاتورة يوم 20/12");
  assertFalse(text.includes("المعروف سعره"));
});

Deno.test("a medicine name is shown without the price tag words", () => {
  assertEquals(shownMedicine("كونكور 5 سعر جديد"), "كونكور 5");
  assertEquals(shownMedicine("أوجمنتين (سعر قديم)"), "أوجمنتين");
});

function house(low: PlanItem[], extra: Partial<ShopPlan> = {}): ShopPlan {
  return { medicines: [], low, listed: [], more: [], currency: "EGP", near: [], pointHours: 2, days: 7, ...extra };
}

const item = (
  name: string, state: "out" | "due" | "listed", amount: number | null, unit: string | null,
  offers: Array<[string, number, string]> = [], everyDays?: number,
): PlanItem => {
  const all = offers.map(([shop, price, from]) => ({ shop, price, from, unit: from.startsWith("من فاتورتك") ? unit : null }));
  return {
    name, state, offers: all, best: all[0] ?? null,
    qty: amount === null ? null : { amount, unit, ...(everyDays ? { everyDays, times: 1 } : {}) }, qtyUnknown: amount === null,
  };
};

Deno.test("golden: a house of twelve things reads as a list grouped by shop", () => {
  const own = "من فاتورتك يوم 2026-12-12";
  const nada = "سوق الندى", baraka = "خضار البركة";
  const low = [
    item("لبن", "out", 4, "علبة", [[nada, 45, own]]),
    { ...item("عيش بلدي", "out", 10, "رغيف", [[nada, 2, own]]), alts: ["فينو"] },
    item("زيت", "due", 1, "زجاجة", [[nada, 110, "عرض لحد 2027-01-02"], ["محل الربيع", 95, "من فواتير عملاء زاد امبارح"]]),
    item("طماطم", "out", 2, "كيلو", [[baraka, 20, "من فاتورتك يوم 2026-12-20"]], 5),
    item("خيار", "due", 1, "كيلو", [[baraka, 22, "من فاتورتك يوم 2026-10-02 (ممكن يكون اتغيّر)"]]),
    item("بطاطس", "due", 3, "كيلو", [[baraka, 20, own]]),
    item("سكر", "due", 2, "كيس", [[nada, 34, own]]),
    item("شاي", "due", 12, "علبة", [[nada, 5, own]]),
    item("ملح", "listed", 2, "كيس"),
    item("سمنة", "listed", null, null),
    { ...item("جزر", "listed", null, null), lump: { price: 18, at: "2026-12-05T10:00:00Z" } },
    item("صابون", "listed", 3, null),
  ];
  const text = shopPlanText(
    house(low, { medicines: ["دوا تجريبي"], canWait: ["أرز"], near: [{ name: "سوق الندى", distance_meters: 320 }] }),
    false,
  );
  assertEquals(
    text,
    `مشتريات البيت لـ7 أيام: 12 صنف، 3 خلصوا و5 قربوا يخلصوا على حسب معدل شراكم و4 على القايمة. المعروف سعره 8، بحوالي 560 جنيه.

الأول الدوا، قرب يخلص أو خلص: دوا تجريبي. ده من الصيدلية ومايتأجلش.

من سوق الندى (فيه فرع قريب منك)، حوالي 438 جنيه:
• لبن: 4 علب، العلبة بـ45 (فاتورتك 12/12)
• عيش بلدي (أو فينو): 10 أرغفة، الرغيف بـ2 (فاتورتك 12/12)
• زيت: زجاجة واحدة، بـ110 (عرض لحد 2/1)
• سكر: كيسين، الكيس بـ34 (فاتورتك 12/12)
• شاي: 12 علبة، العلبة بـ5 (فاتورتك 12/12)

من خضار البركة، حوالي 122 جنيه:
• طماطم: 2 كيلو كل 5 أيام، الكيلو بـ20 (فاتورتك 20/12)
• خيار: كيلو، الكيلو بـ22 (فاتورتك 2/10، ممكن يكون اتغيّر)
• بطاطس: 3 كيلو، الكيلو بـ20 (فاتورتك 12/12)

مش عارف سعرهم:
• ملح: كيسين
• سمنة: الكمية مش معروفة من فواتيرك
• جزر: الكمية مش معروفة من فواتيرك، آخر مرة دفعت 18 جنيه من غير وزن في الفاتورة يوم 5/12
• صابون: 3

لسه في البيت ويستنى: أرز.

توفر الأصناف في المحلات النهارده مش معروف عندي.

أقرب محلات ليك:
• سوق الندى، حوالي 300 متر`,
  );
});

Deno.test("twenty-four things stay under the limit and every one is named", () => {
  const low = Array.from({ length: 20 }, (_, i) =>
    item(`صنف تجريبي طويل رقم ${i + 1} عبوة عائلية فاخرة جدا`, "out", 2, "علبة", [[`سوبر ماركت الفجر الكبير فرع ${i % 3 + 1}`, 45 + i, "من فاتورتك يوم 2026-12-12"]]));
  const more = Array.from({ length: 4 }, (_, i) => `صنف زيادة رقم ${i + 1}`);
  const text = shopPlanText(house(low, { more, medicines: ["دوا تجريبي"] }), true);
  assertLess(text.length, 2951);
  assertStringIncludes(text, "دوا تجريبي");
  for (const name of [...low.map((i) => i.name), ...more]) assertStringIncludes(text, name);
});

Deno.test("item 4: shopPlanText labels per-kilo paidBefore price instead of a bare fraction", () => {
  const picked = pickBestPrice({
    ownShops: [],
    before: { name: "جبنة", price: 180, unit: "كيلو", at: "2026-12-20T10:00:00Z", cheaper_by: null },
    where: emptyWhere("جبنة"),
    web: null,
    now: NOW,
  });
  const text = shopPlanText(house([{ name: "جبنة", paid: picked.paid }]), true);
  assertStringIncludes(text, "180 جنيه للكيلو");
  assertFalse(text.includes("0.18"));
});

Deno.test("item 5: loadWhere filters zad_deals by customer currency and skips deals query when currency is blank", async () => {
  const mkSb = () => {
    const dealQueries: Array<Record<string, unknown>> = [];
    const deals = [
      { store: "سوق النور", item_name: "رز 1 كيلو", price: 35, country: "EG", currency: "EGP", price_before: 40, valid_until: null, source_kind: "flyer", source_url: "https://carrefouregypt.com/offer" },
      { store: "سوق بنده", item_name: "رز 1 كيلو", price: 10, country: "EG", currency: "SAR", price_before: 12, valid_until: null, source_kind: "flyer", source_url: "https://panda.com.sa/offer" },
    ];
    const from = (table: string) => {
      const eqs: Record<string, unknown> = {};
      // deno-lint-ignore no-explicit-any
      const q: any = {
        select: () => q,
        eq: (c: string, v: unknown) => { eqs[c] = v; return q; },
        not: () => q,
        gte: () => q,
        gt: () => q,
        order: () => q,
        limit: () => q,
        maybeSingle: () => Promise.resolve({ data: table === "zad_customer_profile" ? { city: "القاهرة" } : null, error: null }),
        then: (res: (v: unknown) => unknown) => {
          if (table === "zad_deals") {
            dealQueries.push({ ...eqs });
            const filtered = deals.filter((d) => Object.entries(eqs).every(([k, v]) => (d as Record<string, unknown>)[k] === v));
            return Promise.resolve({ data: filtered, error: null }).then(res);
          }
          return Promise.resolve({ data: [], error: null }).then(res);
        },
      };
      return q;
    };
    return { sb: { from } as unknown as SupabaseClient, dealQueries };
  };

  const withCur = mkSb();
  const resEgp = await loadWhere(withCur.sb, "u1", "EGP", "EG");
  assertEquals(withCur.dealQueries.length, 1);
  assertEquals(withCur.dealQueries[0].currency, "EGP");
  assertEquals(resEgp.deals.map((d) => d.store), ["سوق النور"]);

  const blankCur = mkSb();
  const resBlank = await loadWhere(blankCur.sb, "u1", "   ", "EG");
  assertEquals(blankCur.dealQueries.length, 0);
  assertEquals(resBlank.deals, []);
});

Deno.test("item 6: pack deal is never multiplied by a fraction of a kilo, and cheaperElsewhere requires matching known units", () => {
  // Pack deal (90 EGP) with 0.5 كيلو qty => 90 for 1 trip, 180 for 2 trips
  const dealOffer = { shop: "ماركت الواحة", price: 90, from: "عرض" };
  assertEquals(
    planSuggestion([{ name: "جبنة", best: dealOffer, offers: [dealOffer], qty: { amount: 0.5, unit: "كيلو" }, priceMultiplier: 1 }]).knownTotal,
    90,
  );
  assertEquals(
    planSuggestion([{ name: "جبنة", best: dealOffer, offers: [dealOffer], qty: { amount: 0.5, unit: "كيلو", everyDays: 3, times: 2 }, priceMultiplier: 2 }]).knownTotal,
    180,
  );
  // Own receipt per kilo (180 per كيلو) for 0.5 كيلو => 90
  const ownOffer = { shop: "ماركت الواحة", price: 180, from: "من فاتورتك يوم 2026-12-20", unit: "كيلو" };
  assertEquals(
    planSuggestion([{ name: "جبنة", best: ownOffer, offers: [ownOffer], qty: { amount: 0.5, unit: "كيلو" }, priceMultiplier: 1 }]).knownTotal,
    90,
  );

  // Unknown units => no "وأرخص في" (anchor سوق الندى with another item so it is chosen as the stop)
  const anchor = {
    name: "سكر",
    best: { shop: "سوق الندى", price: 30, from: "من فاتورتك يوم 2026-12-20", unit: "كيس" },
    offers: [{ shop: "سوق الندى", price: 30, from: "من فاتورتك يوم 2026-12-20", unit: "كيس" }],
  };
  const unknownUnitsText = shopPlanText(house([anchor, {
    name: "زيت",
    best: { shop: "سوق الندى", price: 110, from: "عرض", unit: null },
    offers: [
      { shop: "سوق الندى", price: 110, from: "عرض", unit: null },
      { shop: "محل الربيع", price: 95, from: "من فواتير عملاء زاد", unit: null },
    ],
  }]), true);
  assertStringIncludes(unknownUnitsText, "من سوق الندى");
  assertFalse(unknownUnitsText.includes("وأرخص في"));

  // Different known units (علبة vs كرتونة) => no "وأرخص في"
  const diffUnitsText = shopPlanText(house([anchor, {
    name: "لبن",
    best: { shop: "سوق الندى", price: 400, from: "من فاتورتك يوم 2026-12-20", unit: "كرتونة" },
    offers: [
      { shop: "سوق الندى", price: 400, from: "من فاتورتك يوم 2026-12-20", unit: "كرتونة" },
      { shop: "محل الربيع", price: 45, from: "من فاتورتك يوم 2026-12-20", unit: "علبة" },
    ],
  }]), true);
  assertStringIncludes(diffUnitsText, "من سوق الندى");
  assertFalse(diffUnitsText.includes("وأرخص في"));

  // Equivalent known units (كيلو vs كجم) => shows "وأرخص في"
  const sameUnitsText = shopPlanText(house([anchor, {
    name: "رز",
    best: { shop: "سوق الندى", price: 50, from: "من فاتورتك يوم 2026-12-20", unit: "كيلو" },
    offers: [
      { shop: "سوق الندى", price: 50, from: "من فاتورتك يوم 2026-12-20", unit: "كيلو" },
      { shop: "محل الربيع", price: 40, from: "من فاتورتك يوم 2026-12-20", unit: "كجم" },
    ],
  }]), true);
  assertStringIncludes(sameUnitsText, "وأرخص في محل الربيع بـ40");
});
