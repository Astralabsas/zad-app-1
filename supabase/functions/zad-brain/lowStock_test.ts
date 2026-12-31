import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { lowStockToAdd, productFamilyOf, normalizeItemName } from "./lowStock.ts";

Deno.test("an item bought from the list before comes back when it runs low", () => {
  // Only open rows are passed: the old purchased row no longer hides it.
  assertEquals(lowStockToAdd([{ item_name: "لبن", quantity: 0 }], []), ["لبن"]);
});

Deno.test("already open on the list: not added twice, spelling-insensitive", () => {
  assertEquals(lowStockToAdd([{ item_name: "زبدة طبيعية", quantity: 1 }], ["  زبده   طبيعيه "]), []);
});

Deno.test("the item's own threshold wins over the default of one", () => {
  const pantry = [
    { item_name: "بيض", quantity: 4, low_stock_threshold: 6 },
    { item_name: "رز", quantity: 2, low_stock_threshold: null },
    { item_name: "سكر", quantity: 1 },
  ];
  assertEquals(lowStockToAdd(pantry, []), ["بيض", "سكر"]);
});

Deno.test("each name once; blank names and junk quantities skipped", () => {
  const pantry = [
    { item_name: "زيت", quantity: 0 },
    { item_name: "زيت ", quantity: 1 },
    { item_name: "", quantity: 0 },
    { item_name: "ملح", quantity: "abc" },
    { item_name: "خل", quantity: -1 },
  ];
  assertEquals(lowStockToAdd(pantry, [null]), ["زيت"]);
});

Deno.test("normalizeItemName folds alef, taa marbuta, yaa and spaces", () => {
  assertEquals(normalizeItemName(" أرز  مصرى "), "ارز مصري");
});

Deno.test("٨ إزازات مية من ٥ ماركات مخزون واحد — مش ناقص", () => {
  const pantry = [
    { item_name: "ماء إيلان", quantity: 1 }, { item_name: "ماء بونا", quantity: 1 },
    { item_name: "مياه إيلانو", quantity: 0 }, { item_name: "مياه داساني", quantity: 1 },
    { item_name: "مياه نستله", quantity: 5 },
  ];
  assertEquals(lowStockToAdd(pantry, []), []);
});

Deno.test("السلعة الأساسية لما مجموعها يوصل الحد بتنزل مرة باسمها", () => {
  const pantry = [{ item_name: "ماء إيلان", quantity: 0 }, { item_name: "مياه نستله", quantity: 1 }];
  assertEquals(lowStockToAdd(pantry, []), ["مياه"]);
  assertEquals(lowStockToAdd(pantry, ["مياه"]), []);
});

Deno.test("كل صنف مخزون لوحده: زيت زيتون مش عباد، وبسمتي مش أبيض", () => {
  assertEquals(productFamilyOf("زيت زيتون"), "زيت زيتون");
  assertEquals(productFamilyOf("زيت عباد الشمس"), "زيت عباد الشمس");
  assertEquals(productFamilyOf("الأرز البسمتي"), "رز بسمتي");
  const pantry = [{ item_name: "رز بسمتي", quantity: 0 }, { item_name: "رز أبيض", quantity: 5 }];
  assertEquals(lowStockToAdd(pantry, []), ["رز بسمتي"]);
  assertEquals(lowStockToAdd(pantry, ["رز أبيض"]), ["رز بسمتي"]);
});

Deno.test("سطر مفتوح بماركة من نفس السلعة = على القايمة خلاص", () => {
  assertEquals(lowStockToAdd([{ item_name: "مياه", quantity: 0 }], ["ماء إيلان"]), []);
  assertEquals(lowStockToAdd([{ item_name: "جبنة رومي دومتي", quantity: 0 }], ["جبنه رومي"]), []);
});

Deno.test("التعبئة والـ«ماية» مابتخبيش السلعة — نفس جدول التطبيق (2026-10-01)", () => {
  assertEquals(productFamilyOf("عبوة مياه"), "مياه");
  assertEquals(productFamilyOf("كرتونة ماية"), "مياه");
  assertEquals(productFamilyOf("كيس سكر"), "سكر");
  assertEquals(productFamilyOf("علبة حفظ طعام"), null);
  assertEquals(productFamilyOf("علبة"), null);
});

Deno.test("productFamilyOf: brand-first water joins the water family, other staples do not", () => {
  // The owner's pantry on 2026-10-01: «صافي مياه معدنية 1.5 لتر» beside nine other water rows.
  assertEquals(productFamilyOf("صافي مياه معدنية 1.5 لتر"), "مياه");
  assertEquals(productFamilyOf("نستله مياه"), "مياه");
  assertEquals(productFamilyOf("ماء صافى"), "مياه");
  assertEquals(productFamilyOf("بسكويت شاي"), null);
  assertEquals(productFamilyOf("عصير سكر"), null);
});

Deno.test("an occasional item that ran out does not go on the list (ZAD_PLAN ٣.١٠)", () => {
  // The owner, 2026-10-19: «باكل رنجة كل شهرين تلاتة وعمال يفكرني بيها».
  const pantry = [
    { item_name: "رنجة", quantity: 0 },
    { item_name: "لبن", quantity: 0 },
    { item_name: "رز بسمتي", quantity: 0 },
  ];
  assertEquals(lowStockToAdd(pantry, [], ["  رنجه "]), ["لبن", "رز بسمتي"]);
  assertEquals(lowStockToAdd(pantry, []), ["رنجة", "لبن", "رز بسمتي"]);
});

Deno.test("item 8: in one product family, due stays AND while rebuys (buys again) is OR", async () => {
  const pair = [
    { item_name: "مياه صافي 1.5 لتر", quantity: 0 },
    { item_name: "مياه بركة 1.5 لتر", quantity: 0 },
  ];
  // Both due, only one rebuys => included as family
  assertEquals(
    lowStockToAdd(pair, [], [], () => true, (r) => r.item_name === "مياه صافي 1.5 لتر"),
    ["مياه"],
  );
  // Only one due, same one rebuys => excluded (due is AND)
  assertEquals(
    lowStockToAdd(pair, [], [], (r) => r.item_name === "مياه صافي 1.5 لتر", (r) => r.item_name === "مياه صافي 1.5 لتر"),
    [],
  );
  // Both due, neither rebuys => excluded (rebuys is OR)
  assertEquals(
    lowStockToAdd(pair, [], [], () => true, () => false),
    [],
  );
  // Standalone item: due=true, rebuys=false => excluded
  assertEquals(
    lowStockToAdd([{ item_name: "كستناء مقشرة", quantity: 0 }], [], [], () => true, () => false),
    [],
  );

  // Night job caller in index.ts passes due and buysAgain separately
  const src = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  const at = src.indexOf("const verdict = await loadRestockVerdicts(sbDream, u.id, dreamFamily);");
  assertEquals(at > 0, true);
  const block = src.slice(at, src.indexOf("if (toAdd.length)", at));
  assertEquals(block.includes("(row: JudgedRow) => verdict(row).due"), true);
  assertEquals(block.includes("(row: JudgedRow) => buysAgain(row, verdict(row))"), true);
});
