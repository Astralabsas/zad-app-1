import { assert, assertEquals } from "jsr:@std/assert@1";
import { intentToolHints, routeSpecialists, saysMedicineCourse } from "./specialists.ts";
import { forcedIntentTool } from "./forcedIntent.ts";

Deno.test("first-person medicine course goes to the pharmacy and forces add_pharmacy_item", () => {
  for (const said of [
    "انا باخد أوجمنتين ٣ مرات في اليوم لمدة ٥ أيام",
    "باخد اوجمنتين مرتين في اليوم لمدة اسبوع",
    "أنا هاخد Augmentin كل ٨ ساعات لمدة 5 أيام",
    "ماما بتاخد أوجمنتين مرة واحدة يوميا ل ١٠ ايام",
  ]) {
    assertEquals(routeSpecialists(said).primary, "pharmacy", said);
    const hints = intentToolHints(said);
    assert(hints.includes("add_pharmacy_item"), said);
    assertEquals(forcedIntentTool(said, hints), "add_pharmacy_item", said);
  }
});

Deno.test("a question or a plain habit is not a course", () => {
  for (const said of [
    "باخد أوجمنتين إزاي؟",
    "باخد أوجمنتين ٣ مرات في اليوم لمدة ٥ أيام صح؟",
    "باخد الاتوبيس مرتين في اليوم",
    "باخد درس مرتين في الاسبوع لمدة شهر",
  ]) {
    assert(!saysMedicineCourse(said), said);
    assert(!intentToolHints(said).includes("add_pharmacy_item"), said);
  }
});
