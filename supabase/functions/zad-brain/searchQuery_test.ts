import { assertEquals } from "jsr:@std/assert@1";
import { dropGuessedYear } from "./searchQuery.ts";

const ask = "مين كسب كاس العالم للأندية آخر مرة؟";

Deno.test("a year the model guessed is dropped when the customer asked for the latest", () => {
  assertEquals(dropGuessedYear("FIFA Club World Cup 2023 winner", ask), "FIFA Club World Cup winner");
  assertEquals(dropGuessedYear("الفائز بكأس العالم للأندية ٢٠٢٣", ask), "الفائز بكأس العالم للأندية");
  assertEquals(dropGuessedYear("Premier League 2023-24 champion", "مين بطل الدوري الإنجليزي الحالي"), "Premier League champion");
});

Deno.test("a year the customer said, a question that is not about the latest, and other numbers stay", () => {
  assertEquals(dropGuessedYear("Club World Cup 2023 winner", "مين كسب آخر نسخة قبل ٢٠٢٥؟"), "Club World Cup 2023 winner");
  assertEquals(dropGuessedYear("World Cup 2018 winner", "مين كسب المونديال في روسيا"), "World Cup 2018 winner");
  assertEquals(dropGuessedYear("سعر ايفون 15 و20000 جنيه", "سعره كام دلوقتي"), "سعر ايفون 15 و20000 جنيه");
  assertEquals(dropGuessedYear("2023", ask), "2023");
  assertEquals(dropGuessedYear("x 2023", undefined), "x 2023");
});
