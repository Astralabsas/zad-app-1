import { assertEquals } from "jsr:@std/assert";
import { isSuhoorSuitable } from "./suhoorSuitable.ts";

Deno.test("isSuhoorSuitable: light items and unknown items are suitable", () => {
  for (const n of ["فول مدمس", "زبادي بالفاكهة", "جبنة قريش", "بيض مسلوق", "شوفان باللبن", "موز", "فلفل رومي", "Boiled eggs", "بيض مقلي", "بيضة مقلية", "أومليت", "اومليت بالجبنة", "fried egg", "omelette", "دجاج مشوي", "oats with yogurt"]) {
    assertEquals(isSuhoorSuitable(n), true, n);
  }
  assertEquals(isSuhoorSuitable({ name: "" }), true);
});

Deno.test("isSuhoorSuitable: heavy, salted, pickled and spicy items are excluded (Arabic variants and English)", () => {
  for (const n of ["فسيخ", "الرنجة", "رنجه مدخنه", "مخلل خيار", "المخللات", "طرشي", "شطة", "الشَّطَّة", "فلفل حار", "كفتة حارة", "بطاطس مقلية", "بطاطس محمرة", "طعمية", "فلافل مقلية", "فراخ بانيه", "مقلي عميق", "زلابية", "سمبوسك مقلي",
    "Fesikh", "smoked herring", "pickles", "chili sauce", "shatta", "spicy chicken", "deep fried fish", "falafel", "french fries", "samosa"]) {
    assertEquals(isSuhoorSuitable(n), false, n);
  }
});

Deno.test("isSuhoorSuitable: an exclusion word in the ingredients excludes the dish", () => {
  assertEquals(isSuhoorSuitable({ name: "ساندوتش", ingredients: ["عيش", "جبنة", "مخلل"] }), false);
  assertEquals(isSuhoorSuitable({ name: "ساندوتش", ingredients: ["عيش", "جبنة"] }), true);
});

Deno.test("isSuhoorSuitable: an explicit classification beats the word lists", () => {
  assertEquals(isSuhoorSuitable({ name: "فلافل", suhoor_suitable: true }), true);
  assertEquals(isSuhoorSuitable({ name: "زبادي", suhoor_suitable: false }), false);
  assertEquals(isSuhoorSuitable({ name: "فلافل", suhoor_suitable: null }), false);
});
