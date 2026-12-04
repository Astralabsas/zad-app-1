// The app and the server must read a product the same way: the same tables, and the same
// cases (zad_flutter/test/fixtures/product_identity_cases.json, also run by
// zad_flutter/test/features/inventory/product_identity_test.dart).
import { assertEquals } from "jsr:@std/assert@1";
import { identifyProduct, productFamilyOf, productWords, RULES, unclearPair } from "./productKind.ts";

const read = (path: string) => Deno.readTextFile(new URL(`../../../zad_flutter/${path}`, import.meta.url));
const cases = JSON.parse(await read("test/fixtures/product_identity_cases.json"));

Deno.test("the app's tables are the server's", async () => {
  const dart = await read("lib/shared/inventory/domain/product_identity.dart");
  const json = dart.split("const String kProductRulesJson = '''")[1].split("''';")[0];
  assertEquals(JSON.parse(json), RULES);
});

Deno.test("the shared identity cases", () => {
  for (const [name, label] of cases.identify) assertEquals(productFamilyOf(name), label, name);
});

Deno.test("two variants of one type are two things, and are never asked about", () => {
  for (const [a, b, different] of cases.differentVariants) {
    const x = identifyProduct(a);
    const y = identifyProduct(b);
    const found = x.type !== null && x.type === y.type && !!x.variant && !!y.variant && x.variant !== y.variant;
    assertEquals(found, different, `${a} | ${b}`);
    if (different) assertEquals(unclearPair(a, b), null, `${a} | ${b}`);
  }
});

Deno.test("a stock's name reads back as itself, and every table word is already normalised", () => {
  for (const type of RULES.types) {
    assertEquals(productFamilyOf(type.label), type.label);
    for (const v of type.variants) assertEquals(productFamilyOf(`${type.label} ${v.label}`), `${type.label} ${v.label}`);
  }
  const words = [
    ...RULES.packaging, ...RULES.units, ...RULES.neutral, ...RULES.waterBrands, ...RULES.brands,
    ...RULES.types.flatMap((t) => [...t.heads, ...t.neutral, ...t.not, ...t.variants.flatMap((v) => v.words)]),
  ];
  for (const w of words) assertEquals(productWords(w), [w], w);
});

Deno.test("«دول نفس الحاجة؟» only when it is genuinely unclear", () => {
  assertEquals(unclearPair("لبن", "حليب"), "synonym");
  assertEquals(unclearPair("لبن جهينة", "حليب المراعي"), "synonym");
  assertEquals(unclearPair("شيبسي", "كيس شيبسي"), "pack");
  for (const [a, b] of [
    ["مياه إيلانو", "عبوة مياه"], ["رز", "رز بسمتي"], ["رز بسمتي", "رز أبيض"], ["جبنة رومي", "جبنة بيضاء"],
    ["جبنة", "جبنة كيري"], ["بيض", "جبنة بيضاء"], ["لبن قليل الدسم", "حليب قليل الدسم"], ["لبن", "لبن رايب"],
    ["كريم شعر", "كريم وش"], ["زيت", "زيتون"],
  ]) assertEquals(unclearPair(a, b), null, `${a} | ${b}`);
});
