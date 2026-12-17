import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { stripRawMarkdown } from "./cleanOutput.ts";

Deno.test("stripRawMarkdown strips bold in English and Arabic", () => {
  assertEquals(
    stripRawMarkdown("**Concor 2.5** updated for **Mony**"),
    "Concor 2.5 updated for Mony",
  );
  assertEquals(
    stripRawMarkdown("تم تحديث **كونكور 2.5** لـ **موني**"),
    "تم تحديث كونكور 2.5 لـ موني",
  );
});

Deno.test("stripRawMarkdown strips underline, strikethrough, inline code, headings, and stray **", () => {
  assertEquals(
    stripRawMarkdown("### Summary\n## Sub\n# Top\n__Important__ ~~old~~ `new` **stray"),
    "Summary\nSub\nTop\nImportant old new stray",
  );
});

Deno.test("stripRawMarkdown preserves URLs and formats Markdown links cleanly", () => {
  assertEquals(
    stripRawMarkdown("Check [Zad](https://zad.app/invite?code=ABC__123&x=**1**) now"),
    "Check Zad (https://zad.app/invite?code=ABC__123&x=**1**) now",
  );
  assertEquals(
    stripRawMarkdown("Open [https://zad.app/help](https://zad.app/help)"),
    "Open https://zad.app/help",
  );
  assertEquals(
    stripRawMarkdown("Bare URL https://example.com/a__b/c#section stays intact"),
    "Bare URL https://example.com/a__b/c#section stays intact",
  );
});

Deno.test("stripRawMarkdown preserves arithmetic, currency, numbers, and emojis", () => {
  assertEquals(stripRawMarkdown("2 * 3 = 6 and 10 * 5 = 50"), "2 * 3 = 6 and 10 * 5 = 50");
  assertEquals(stripRawMarkdown("Paid 120.50 TRY 💵 for lunch"), "Paid 120.50 TRY 💵 for lunch");
});
