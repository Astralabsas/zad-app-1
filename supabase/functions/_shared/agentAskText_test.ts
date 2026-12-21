import { assertEquals } from "jsr:@std/assert@1";
import { askOwnerText, relayAnswerText, declinedText } from "./agentAskText.ts";

Deno.test("askOwnerText - basic and fallback", () => {
  assertEquals(
    askOwnerText("أحمد", "الأكل", "بتحب إيه؟"),
    "أحمد سأل عن الأكل: «بتحب إيه؟». أرد عليه باللي أعرفه؟",
  );
  assertEquals(
    askOwnerText("  ", "الأكل", "بتحب إيه؟"),
    "حد من العيلة سأل عن الأكل: «بتحب إيه؟». أرد عليه باللي أعرفه؟",
  );
});

Deno.test("askOwnerText - truncation at 140", () => {
  const q140 = "a".repeat(140);
  assertEquals(
    askOwnerText("أحمد", "دومين", q140),
    `أحمد سأل عن دومين: «${q140}». أرد عليه باللي أعرفه؟`,
  );
});

Deno.test("askOwnerText - truncation at 141", () => {
  const q141 = "a".repeat(141);
  const expectedQ = "a".repeat(140) + "…";
  assertEquals(
    askOwnerText("أحمد", "دومين", q141),
    `أحمد سأل عن دومين: «${expectedQ}». أرد عليه باللي أعرفه؟`,
  );
});

Deno.test("relayAnswerText - basic and fallback", () => {
  assertEquals(
    relayAnswerText("سارة", " بحب الكشري "),
    "عقل سارة رد: بحب الكشري",
  );
  assertEquals(
    relayAnswerText("", "تمام"),
    "عقل حد من العيلة رد: تمام",
  );
});

Deno.test("declinedText - basic and fallback", () => {
  assertEquals(
    declinedText("علي"),
    "علي مش عايز يشارك ده دلوقتي.",
  );
  assertEquals(
    declinedText(" "),
    "حد من العيلة مش عايز يشارك ده دلوقتي.",
  );
});
