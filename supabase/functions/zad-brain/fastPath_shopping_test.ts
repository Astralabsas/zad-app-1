// «ضيف لبن للقايمة» من غير موديل — صنف واحد بس، والباقي للموديل زي ما هو (م٤.١).
import { assertEquals } from "jsr:@std/assert@1";
import { parseFastPath } from "./fastPath.ts";
import { EVAL_CASES } from "./evals/cases.ts";

Deno.test("one plain item to the shopping list is parsed without a model", () => {
  assertEquals(parseFastPath("ضيف لبن للقايمة"), { kind: "shopping_add", items: ["لبن"] });
  assertEquals(parseFastPath("أضف عيش لقايمة التسوق"), { kind: "shopping_add", items: ["عيش"] });
  assertEquals(parseFastPath("حط زيت عباد الشمس في القايمة"), { kind: "shopping_add", items: ["زيت عباد الشمس"] });
  assertEquals(parseFastPath("ضيف رز للتسوق"), { kind: "shopping_add", items: ["رز"] });
});

Deno.test("quantity, unit, second item or anything ambiguous goes to the model", () => {
  for (const m of [
    "ضيف لبن ٢ للقايمة",            // quantity
    "ضيف كيلو سكر للقايمة",          // unit
    "ضيف لبن للقايمة بس مش دلوقتي",  // trailing clause
    "ضيف دوا للقايمة",               // pharmacy, not shopping
    "ضيف موعد الدكتور للقايمة",      // appointment
    "ضيف لبن للمخزن",                // pantry, not the list
    "ضيف ٥٠ جنيه للقايمة",           // money
    "ضيف لبن",                       // no destination
    "ضيف شوية حاجات حلوة كتير للقايمة", // too many words
    "ضيف لبن للقايمة؟",
  ]) {
    assertEquals(parseFastPath(m), null, m);
  }
});

Deno.test("several items, and words that start with و on their own", () => {
  const items = (m: string) => {
    const r = parseFastPath(m);
    return r?.kind === "shopping_add" ? r.items : null;
  };
  assertEquals(items("ضيف رز وسكر وزيت للقايمة"), ["رز", "سكر", "زيت"]);
  assertEquals(items("زود عيش ع اللسته"), ["عيش"]);
  assertEquals(items("ضف حليب وخبز للمقاضي"), ["حليب", "خبز"]);
  assertEquals(items("ضيف لبن، عيش للقايمة"), ["لبن", "عيش"]);
  assertEquals(items("ضيف ورق عنب للقايمة"), ["ورق عنب"]);
  assertEquals(items("ضيف ويفر ووايتكس للقايمة"), ["ويفر", "وايتكس"]);
  // «لبن ورق عنب»: is «ورق» a second item or part of the first? The model decides.
  assertEquals(items("ضيف لبن ورق عنب للقايمة"), null);
  assertEquals(items("ضيف ا1 و ب2 للقايمة"), null);
  assertEquals(items("ضيف رز وسكر وزيت وملح وشاي وبن ولبن للقايمة"), null);
});

Deno.test("the eval set's list messages match, and no other case does", () => {
  const got = EVAL_CASES.filter((c) => parseFastPath(c.message)?.kind === "shopping_add").map((c) => c.id);
  assertEquals(got, ["log_shopping_item", "log_shopping_three", "log_shopping_typo", "dia_saudi_shopping", "child_shopping"]);
});
