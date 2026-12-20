import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { currentHolderLine, dropGuessedYear } from "./searchQuery.ts";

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

const wiki = {
  title: "FIFA Club World Cup",
  snippet: "It returned in 2005 as an annual competition until 2023. Following the 2023 edition, the tournament was restructured. The current world champions are Chelsea, who defeated...",
};

Deno.test("the sentence that names the current holder goes before the results", () => {
  const line = currentHolderLine([{ title: "2023 edition", snippet: "Manchester City won in 2023." }, wiki], ask);
  assertStringIncludes(line, "The current world champions are Chelsea");
  assert(!line.includes("2005"));
  assertStringIncludes(currentHolderLine([{ title: "الدوري", snippet: "بدأ سنة 1948. بطل الدوري الحالي هو الأهلي." }], ask), "هو الأهلي");
});

Deno.test("no holder line for other questions, or when no result says who holds it now", () => {
  assertEquals(currentHolderLine([wiki], "إيه هي كاس العالم للأندية؟"), "");
  assertEquals(currentHolderLine([wiki], undefined), "");
  assertEquals(currentHolderLine([{ title: "الدولار", snippet: "The current exchange rate is 50. السعر الحالي ٥٠." }], "الدولار بكام دلوقتي"), "");
});
