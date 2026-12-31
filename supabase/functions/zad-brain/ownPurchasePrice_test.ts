import { assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { ownPriceAnswer, ownPriceReply, ownPricesFor, ownShopPrices, paidBefore, type PaidRow, unweighedPaid, usualBuy } from "./ownPurchasePrice.ts";

const rows = [
  { created_at: "2026-11-20T10:00:00Z", shop: "بشاير للخضراوات والفاكهة", lines: [
    { name: "ملوخية", quantity: 2, unit: "كجم", price: 50, to: "pantry" },
    { name: "طماطم", quantity: 3, unit: "كجم", price: 60, to: "pantry" },
    { name: "باذنجان", quantity: 1, price: 0, to: "pantry" },
  ] },
  { created_at: "2026-11-27T10:00:00Z", shop: null, lines: [{ name: "الملوخية", quantity: 1, unit: "كجم", price: 30 }] },
];

Deno.test("«سعر الملوخية كام» returns the price recorded on the receipt lines, newest first", () => {
  const p = ownPricesFor(rows, "ملوخية");
  assertEquals(p.length, 2);
  assertEquals(p[0].unitPrice, 30);
  assertEquals(p[1].unitPrice, 25, "50 for 2 kg = 25 per kg");
  assertEquals(p[1].shop, "بشاير للخضراوات والفاكهة");
  const reply = ownPriceReply(p, "ملوخية", "EGP")!;
  assertEquals(reply.includes("25 EGP لكل كجم"), true);
});

Deno.test("a line with no price, another item, or a bank-total row yields nothing", () => {
  assertEquals(ownPricesFor(rows, "باذنجان"), []);
  assertEquals(ownPricesFor(rows, "لبن"), []);
  assertEquals(ownPricesFor([{ created_at: "2026-11-01", lines: [] }], "ملوخية"), []);
  assertEquals(ownPriceReply([], "ملوخية", "EGP"), null);
});

function sbWith(purchases: unknown[], tx: unknown[] = []) {
  return {
    from: (table: string) => {
      const data = table === "zad_purchases" ? purchases : tx;
      const q: Record<string, unknown> = {};
      for (const m of ["select", "eq", "gte", "order", "limit", "in"]) q[m] = () => q;
      q.then = (res: (v: unknown) => unknown) => Promise.resolve({ data, error: null }).then(res);
      return q;
    },
  } as unknown as SupabaseClient;
}

Deno.test("no receipt lines for the item (bank-total-only) => null, so check_price_online falls through to the web search", async () => {
  assertEquals(await ownPriceAnswer(sbWith([]), "u", "ملوخية", "EGP"), null);
  assertEquals(await ownPriceAnswer(sbWith([{ lines: [], created_at: "2026-11-20", transaction_id: "t" }]), "u", "ملوخية", "EGP"), null);
});

Deno.test("receipt lines present => the recorded price with the shop from the transaction", async () => {
  const r = await ownPriceAnswer(
    sbWith(rows.map((x, i) => ({ ...x, transaction_id: `t${i}` })), [{ id: "t0", title: "بشاير" }]), "u", "ملوخية", "EGP");
  assertEquals(r?.includes("25 EGP لكل كجم"), true);
  assertEquals(r?.includes("بشاير"), true);
});

Deno.test("ownPriceAnswer prefers merchant_name over title and drops package names or generic titles", async () => {
  const r1 = await ownPriceAnswer(
    sbWith(
      [{ created_at: "2026-11-20T10:00:00Z", transaction_id: "t0", lines: [{ name: "ملوخية", quantity: 1, unit: "كجم", price: 28 }] }],
      [{ id: "t0", merchant_name: "أسواق الشريف", title: "مشتريات البيت" }],
    ),
    "u", "ملوخية", "EGP",
  );
  assertEquals(r1?.includes("من أسواق الشريف"), true);

  const r2 = await ownPriceAnswer(
    sbWith(
      [{ created_at: "2026-11-20T10:00:00Z", transaction_id: "t0", lines: [{ name: "ملوخية", quantity: 1, unit: "كجم", price: 28 }] }],
      [{ id: "t0", merchant_name: "com.whatsapp", title: "بقالة" }],
    ),
    "u", "ملوخية", "EGP",
  );
  assertEquals(r2?.includes("بقالة"), false);
  assertEquals(r2?.includes("com.whatsapp"), false);
});

Deno.test("ownShopPrices: latest per shop, unitPrice = price/qty, comparable=true sorted cheapest first", () => {
  const paid: PaidRow[] = [
    // أقدم سعر في كارفور ماركت (لازم يتبدل بالأحدث في كارفور)
    { created_at: "2026-10-01T10:00:00Z", currency: "EGP", shop: "كارفور ماركت", lines: [{ name: "زيت عباد 1.5 لتر", quantity: 1, unit: "زجاجة", price: 70 }] },
    // الأحدث في كارفور: 2 زجاجة بـ 190 = 95 للزجاجة
    { created_at: "2026-11-15T10:00:00Z", currency: "EGP", shop: "كارفور", lines: [{ name: "زيت عباد ١٫٥ لتر", quantity: 2, unit: "زجاجة", price: 190 }] },
    // أرخص محل: 1500 مل = نفس العبوة 1500ml
    { created_at: "2026-11-10T10:00:00Z", currency: "EGP", shop: "سبينس", lines: [{ name: "زيت عباد 1500 مل", quantity: 1, unit: "زجاجه", price: 88 }] },
    // فاتورة بيت تاني أو عملة تانية أو عملة null أو من غير محل: مايدخلوش
    { created_at: "2026-11-20T10:00:00Z", currency: "EGP", shop: "كازيون", by_house: true, lines: [{ name: "زيت عباد 1.5 لتر", quantity: 1, unit: "زجاجة", price: 60 }] },
    { created_at: "2026-11-20T10:00:00Z", currency: "SAR", shop: "بنده", lines: [{ name: "زيت عباد 1.5 لتر", quantity: 1, unit: "زجاجة", price: 20 }] },
    { created_at: "2026-11-20T10:00:00Z", currency: null, shop: "فتح الله", lines: [{ name: "زيت عباد 1.5 لتر", quantity: 1, unit: "زجاجة", price: 50 }] },
    { created_at: "2026-11-20T10:00:00Z", currency: "EGP", shop: null, lines: [{ name: "زيت عباد 1.5 لتر", quantity: 1, unit: "زجاجة", price: 55 }] },
  ];

  const res = ownShopPrices(paid, "زيت عباد", "egp");
  assertEquals(res.length, 2);
  assertEquals(res[0], {
    shop: "سبينس",
    name: "زيت عباد 1500 مل",
    unitPrice: 88,
    unit: "زجاجه",
    packSize: "1500ml",
    at: "2026-11-10T10:00:00Z",
    comparable: true,
  });
  assertEquals(res[1], {
    shop: "كارفور",
    name: "زيت عباد ١٫٥ لتر",
    unitPrice: 95,
    unit: "زجاجة",
    packSize: "1500ml",
    at: "2026-11-15T10:00:00Z",
    comparable: true,
  });
});

Deno.test("ownShopPrices: mixed pack sizes or mixed units => comparable=false, newest first without calling one cheaper", () => {
  const mixedPack: PaidRow[] = [
    { created_at: "2026-11-05T10:00:00Z", currency: "EGP", shop: "سبينس", lines: [{ name: "رز 500 جم", quantity: 1, price: 22 }] },
    { created_at: "2026-11-18T10:00:00Z", currency: "EGP", shop: "كارفور", lines: [{ name: "رز 1 كجم", quantity: 1, price: 42 }] },
  ];
  const rPack = ownShopPrices(mixedPack, "رز", "EGP");
  assertEquals(rPack.map((x) => [x.shop, x.packSize, x.comparable]), [
    ["كارفور", "1000g", false],
    ["سبينس", "500g", false],
  ]);

  const mixedUnit: PaidRow[] = [
    { created_at: "2026-11-02T10:00:00Z", currency: "EGP", shop: "سوق النور", lines: [{ name: "طماطم", quantity: 1, unit: "كيس", price: 15 }] },
    { created_at: "2026-11-19T10:00:00Z", currency: "EGP", shop: "خضار الرحمة", lines: [{ name: "طماطم", quantity: 2, unit: "كيلو", price: 44 }] },
  ];
  const rUnit = ownShopPrices(mixedUnit, "طماطم", "EGP");
  assertEquals(rUnit.map((x) => [x.shop, x.unitPrice, x.comparable]), [
    ["خضار الرحمة", 22, false],
    ["سوق النور", 15, false],
  ]);

  // محل واحد بس => comparable=true، ومعالجة وحدات 500g/250ml
  const single = ownShopPrices([
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", shop: "مترو", lines: [{ name: "عصير ٢٥٠ مل", quantity: 1, price: 14 }] },
  ], "عصير", "EGP");
  assertEquals(single.length, 1);
  assertEquals([single[0].packSize, single[0].comparable], ["250ml", true]);
});

Deno.test("usualBuy: odd/even median, does not mix units, ignores missing qty and by_house", () => {
  // فردي: [1, 2, 5] => الوسيط 2؛ ومخلوط مع وحدة تانية (كيس، عينة واحدة) ماتتخلطش مع كجم/كيلو
  const oddRows: PaidRow[] = [
    { created_at: "2026-11-01T10:00:00Z", lines: [{ name: "بطاطس", quantity: 1, unit: "كيلو", price: 20 }] },
    { created_at: "2026-11-05T10:00:00Z", lines: [{ name: "بطاطس", quantity: 5, unit: "كجم", price: 100 }] },
    { created_at: "2026-11-10T10:00:00Z", lines: [{ name: "بطاطس", quantity: 2, unit: "كجم", price: 40 }] },
    { created_at: "2026-11-11T10:00:00Z", lines: [{ name: "بطاطس", quantity: 10, unit: "كيس", price: 150 }] },
    { created_at: "2026-11-12T10:00:00Z", by_house: true, lines: [{ name: "بطاطس", quantity: 20, unit: "كجم", price: 400 }] },
    // من غير كمية أو صفر: مايتعدش
    { created_at: "2026-11-13T10:00:00Z", lines: [{ name: "بطاطس", price: 30, unit: "كجم" }, { name: "بطاطس", quantity: 0, unit: "كجم", price: 10 }] },
  ];
  assertEquals(usualBuy(oddRows, "بطاطس"), { quantity: 2, unit: "كجم", samples: 3 });

  // زوجي: [1, 2, 3, 4] => الوسيط 2.5
  const evenRows: PaidRow[] = [
    { created_at: "2026-11-01T10:00:00Z", lines: [{ name: "لبن 1 لتر", quantity: 1, unit: "علبة", price: 45 }] },
    { created_at: "2026-11-05T10:00:00Z", lines: [{ name: "لبن 1 لتر", quantity: 4, unit: "علبة", price: 180 }] },
    { created_at: "2026-11-08T10:00:00Z", lines: [{ name: "لبن 1 لتر", quantity: 2, unit: "علبه", price: 90 }] },
    { created_at: "2026-11-12T10:00:00Z", lines: [{ name: "لبن 1 لتر", quantity: 3, unit: "علبة", price: 135 }] },
  ];
  assertEquals(usualBuy(evenRows, "لبن"), { quantity: 2.5, unit: "علبة", samples: 4 });

  // تساوي العينات بين وحدتين: يكسب الأحدث، ومن غير خلط
  const tieRows: PaidRow[] = [
    { created_at: "2026-10-01T10:00:00Z", lines: [{ name: "سكر", quantity: 5, unit: "كجم", price: 200 }] },
    { created_at: "2026-11-15T10:00:00Z", lines: [{ name: "سكر", quantity: 2, unit: "كيس", price: 80 }] },
  ];
  assertEquals(usualBuy(tieRows, "سكر"), { quantity: 2, unit: "كيس", samples: 1 });

  // مفيش فواتير أو مفيش كمية صريحة أو كلها by_house => null
  assertEquals(usualBuy([], "سكر"), null);
  assertEquals(usualBuy([{ created_at: "2026-11-01", lines: [{ name: "سكر", price: 40 }] }], "سكر"), null);
  assertEquals(usualBuy([{ created_at: "2026-11-01", lines: [{ name: "سكر", quantity: null, price: 40 }] }], "سكر"), null);
  assertEquals(usualBuy([{ created_at: "2026-11-01", by_house: true, lines: [{ name: "سكر", quantity: 2, unit: "كجم", price: 80 }] }], "سكر"), null);
});

Deno.test("item 3: weighedFirst ignores by_house, skips weighed lines without real qty > 0, converts grams even without counted lines", () => {
  const withByHouse: PaidRow[] = [
    { created_at: "2026-11-10T10:00:00Z", currency: "EGP", shop: "سوق الأمل", lines: [{ name: "جبنة", quantity: 2, unit: "علبة", price: 100 }] },
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", shop: "سوق النور", by_house: true, lines: [{ name: "جبنة", quantity: 500, unit: "جم", price: 90 }] },
  ];
  assertEquals(ownShopPrices(withByHouse, "جبنة", "EGP").map((x) => [x.shop, x.unitPrice, x.unit]), [["سوق الأمل", 50, "علبة"]]);
  assertEquals(usualBuy(withByHouse, "جبنة"), { quantity: 2, unit: "علبة", samples: 1 });

  const missingQty: PaidRow[] = [
    { created_at: "2026-11-10T10:00:00Z", currency: "EGP", shop: "سوق الأمل", lines: [{ name: "جبنة", unit: "كيلو", price: 180 }] },
    { created_at: "2026-11-11T10:00:00Z", currency: "EGP", shop: "سوق الأمل", lines: [{ name: "جبنة", quantity: 0, unit: "جم", price: 90 }] },
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", shop: "سوق الأمل", lines: [{ name: "جبنة", quantity: null, unit: "كجم", price: 90 }] },
  ];
  assertEquals(ownShopPrices(missingQty, "جبنة", "EGP"), []);
  assertEquals(usualBuy(missingQty, "جبنة"), null);

  // Grams-only receipt (no counted line) still converts to kilos
  const gramsOnly: PaidRow[] = [
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", shop: "سوق الأمل", lines: [{ name: "جبنة", quantity: 500, unit: "جم", price: 90 }] },
  ];
  assertEquals(ownShopPrices(gramsOnly, "جبنة", "EGP").map((x) => [x.unitPrice, x.unit]), [[180, "كيلو"]]);
  assertEquals(usualBuy(gramsOnly, "جبنة"), { quantity: 0.5, unit: "كيلو", samples: 1 });
});

Deno.test("item 4: paidBefore prices grams and kilo lines per kilo and skips weighed lines without real qty", () => {
  const gRow: PaidRow[] = [
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", lines: [{ name: "جبنة", quantity: 500, unit: "جم", price: 90 }] },
  ];
  const fromG = paidBefore(gRow, "جبنة", 0, "EGP");
  assertEquals(fromG?.price, 180);
  assertEquals(fromG?.unit, "كيلو");

  const kgFracRow: PaidRow[] = [
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", lines: [{ name: "جبنة", quantity: 0.5, unit: "كيلو", price: 90 }] },
  ];
  const fromKg = paidBefore(kgFracRow, "جبنة", 0, "EGP");
  assertEquals(fromKg?.price, 180);
  assertEquals(fromKg?.unit, "كيلو");

  const noQtyWeighed: PaidRow[] = [
    { created_at: "2026-11-12T10:00:00Z", currency: "EGP", lines: [{ name: "جبنة", unit: "جم", price: 90 }] },
  ];
  assertEquals(paidBefore(noQtyWeighed, "جبنة", 0, "EGP"), null);
});

Deno.test("item 7: unweighedPaid rejects blank currency and non-finite or non-positive prices", () => {
  const nullCur: PaidRow[] = [{ created_at: "2026-11-12T10:00:00Z", currency: null, lines: [{ name: "طماطم", quantity: 1, price: 37 }] }];
  assertEquals(unweighedPaid(nullCur, "طماطم", ""), null);
  assertEquals(unweighedPaid(nullCur, "طماطم", "   "), null);

  for (const bad of [Infinity, -Infinity, NaN, 0, -5]) {
    const row: PaidRow[] = [{ created_at: "2026-11-12T10:00:00Z", currency: "EGP", lines: [{ name: "طماطم", quantity: 1, price: bad }] }];
    assertEquals(unweighedPaid(row, "طماطم", "EGP"), null, `expected null for price=${bad}`);
  }

  const good: PaidRow[] = [{ created_at: "2026-11-12T10:00:00Z", currency: "EGP", lines: [{ name: "طماطم", quantity: 1, price: 37 }] }];
  assertEquals(unweighedPaid(good, "طماطم", "egp")?.price, 37);
});
