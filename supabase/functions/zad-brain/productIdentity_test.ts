import { assertEquals } from "jsr:@std/assert@1";
import { meaningfulWords, offerMatchesNeed, pairKey, productNameKey, samePairCandidates, samePairQuestion } from "./productIdentity.ts";

Deno.test("the key is SQL's zad_inventory_name_key", () => {
  assertEquals(productNameKey("  الحليب  "), "حليب");
  assertEquals(productNameKey("إزازة ماء"), "ازازه ماء");
  assertEquals(productNameKey("مياه معدنية"), "مياه معدنيه");
  assertEquals(productNameKey("ال"), "ال");
  assertEquals(meaningfulWords("صافي مياه معدنية 1.5 لتر"), ["صافي", "مياه", "معدنيه", "1.5"].filter((w) => w !== "1.5"));
});

Deno.test("water, variants and brands are never asked about; milk/حليب is, and goes first", () => {
  const pairs = samePairCandidates(
    ["شيبسي", "مياه إيلانو", "لبن", "عبوة مياه", "إزازة ماء", "حليب", "جبنة رومي", "جبنة بيضا", "رز بسمتي", "رز أبيض", "كيس شيبسي"],
    new Set(),
  );
  assertEquals(pairs.map((p) => `${p.a} / ${p.b} (${p.why})`), ["لبن / حليب (synonym)", "شيبسي / كيس شيبسي (pack)"]);
});

Deno.test("a shared word is not a reason to ask, nor is the same name twice", () => {
  assertEquals(samePairCandidates(["كريم شعر", "كريم وش"], new Set()), []);
  assertEquals(samePairCandidates(["طماطم", "خيار"], new Set()), []);
  assertEquals(samePairCandidates(["الحليب", "حليب"], new Set()), [], "one key is one product");
});

Deno.test("an answered (or recently asked) pair is never asked again", () => {
  const decided = new Set([pairKey("لبن", "حليب")]);
  assertEquals(samePairCandidates(["لبن", "حليب"], decided), []);
  assertEquals(pairKey("لبن", "حليب"), pairKey("الحليب", "لبن"));
});

Deno.test("the question carries its tool and both names", () => {
  const q = samePairQuestion({ a: "لبن", b: "حليب", why: "synonym" });
  assertEquals(q.kind, "same_product");
  assertEquals(q.tool, "answer_same_product");
  assertEquals(q.key, `same:${pairKey("لبن", "حليب")}`);
  assertEquals(q.question.includes("«لبن»") && q.question.includes("«حليب»"), true);
});

// ZAD_PLAN ٤.٦: عرض الصبح كان بيطابق بنص جزئي — «زيت» = «زيتون»، و«لبن» = «لبن زبادي»، و«لبن» ≠ «حليب».
// الاحتياجات من قايمة شرا حقيقية (٢٦/١٠)، والعروض بصيغ المحلات.
Deno.test("offer matches need: by word, synonyms count, sizes and packaging don't", () => {
  const yes: Array<[string, string]> = [
    ["لبن", "حليب المراعي كامل الدسم 1 لتر"],
    ["زيت", "زيت عافية 1.5 لتر"],
    ["اريا لبن كامل الدسم 1 لتر", "لبن المراعي كامل الدسم 1000 مل"],
    ["سكر (10 كيلو)", "سكر الأسرة 1 كيلو"],
    ["رز", "أرز بسمتي أبو كاس 5 كجم"],
    ["جبنة فريش فارم شرائح", "جبنه فريش فارم 500 جم"],
    ["فراخ", "دجاج الوطنية مجمد"],
    ["مياه", "مياه نستله 1.5 لتر"],
  ];
  for (const [need, offer] of yes) assertEquals(offerMatchesNeed(need, offer), true, `${need} | ${offer}`);
});

Deno.test("offer matches need: another staple, a longer word, or a brand alone is not the need", () => {
  const no: Array<[string, string]> = [
    ["زيت", "زيتون أخضر"],
    ["لبن", "لبن زبادي جهينة"],
    ["خبز بلدي طازج", "توست برانش"],
    // الماركة لوحدها شك — مايتقالش في تحية الصبح.
    ["حليب نادك ١ لتر", "نادك عصير برتقال"],
    // التلميح مابيغلبش كلمة أساسيات من عيلة تانية.
    ["حليب نادك", "جبنة نادك قليلة الدسم"],
    ["رز", "زيت بسمتي"],
    ["", "زيت عافية"],
  ];
  for (const [need, offer] of no) assertEquals(offerMatchesNeed(need, offer), false, `${need} | ${offer}`);
});

Deno.test("offer matches need: a word that names one family stands in for it when the offer has no staple word (4.6)", () => {
  const yes: Array<[string, string]> = [
    ["حليب نادك ١ لتر", "نادك كامل الدسم ١٠٠٠ مل"],
    ["لبن", "المراعي قليل الدسم"],
    ["رز بسمتي", "الوليمة بسمتي ٥ كيلو"],
  ];
  for (const [need, offer] of yes) assertEquals(offerMatchesNeed(need, offer), true, `${need} | ${offer}`);
});
