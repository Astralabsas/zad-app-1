// قاعدة السلعة واحدة (تشخيص زاد ١.٥): العقل والتطبيق لازم يجمّعوا نفس الصفوف تحت نفس السلعة — وإلا
// العقل يقول «عندك ٥ مية» والشاشة «١٣». مقارنة الجداول والأمثلة المشتركة في _shared/productKind_test.ts.
import { assertEquals } from "jsr:@std/assert@1";
import { productFamilyOf } from "./lowStock.ts";

Deno.test("the owner's ten water rows are one commodity on the server too", () => {
  for (const name of ["إزازة ماء", "صافي 1.5 لتر", "ماء صافى", "كرتونة ماية", "عبوة مياه", "إيلان", "إيلانو", "بوفانا", "داساني", "نستله"]) {
    assertEquals(productFamilyOf(name), "مياه", name);
  }
  assertEquals(productFamilyOf("نستله نيدو"), null);
  assertEquals(productFamilyOf("صافي لبن"), null);
});
