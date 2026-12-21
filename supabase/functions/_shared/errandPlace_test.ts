import { assertEquals } from "jsr:@std/assert@1";
import { errandPlace } from "./errandPlace.ts";

Deno.test("errandPlace: owner examples", () => {
  assertEquals(errandPlace("هات لبن من كارفور وهو راجع"), "كارفور");
  assertEquals(errandPlace("عيش من الفرن، بسرعة"), "الفرن");
  assertEquals(errandPlace("اشتري دوا من صيدلية العزبي ب 50"), "صيدلية العزبي");
  assertEquals(errandPlace("عند هايبر وان"), "هايبر وان");
  assertEquals(errandPlace("هات حاجة من البيت"), null);
  assertEquals(errandPlace("هات لبن"), null);
  assertEquals(errandPlace("من سوق العبور الكبير جدا النهارده"), "سوق العبور الكبير");
  assertEquals(errandPlace("في المول عشان الهدية"), "المول");
});

Deno.test("errandPlace: digits stop, supermarket, first marker wins", () => {
  assertEquals(errandPlace("من كارفور ٣ علب"), "كارفور");
  assertEquals(errandPlace("هات من السوبر ماركت"), "سوبر ماركت");
  assertEquals(errandPlace("من مترو في المعادي"), "مترو");
  assertEquals(errandPlace("من 5"), null);
});
