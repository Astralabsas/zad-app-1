import { assertEquals } from "jsr:@std/assert@1";
import { decisionCard, type Decision } from "./decisionCard.ts";

Deno.test("invalid empty suggestion", () => {
  const d: Decision = {
    suggestion: "   ",
    reasons: ["reason"],
    confidence: 0.5,
    alternatives: ["alt"],
  };
  const card = decisionCard(d);
  assertEquals(card, {
    title: "",
    why: null,
    sure: "ضعيفة",
    others: null,
    valid: false,
  });
});

Deno.test("invalid confidence NaN", () => {
  const d: Decision = {
    suggestion: "valid",
    reasons: [],
    confidence: NaN,
    alternatives: [],
  };
  const card = decisionCard(d);
  assertEquals(card.valid, false);
  assertEquals(card.title, "");
});

Deno.test("invalid confidence -0.1", () => {
  const d: Decision = {
    suggestion: "valid",
    reasons: [],
    confidence: -0.1,
    alternatives: [],
  };
  const card = decisionCard(d);
  assertEquals(card.valid, false);
});

Deno.test("invalid confidence 1.2", () => {
  const d: Decision = {
    suggestion: "valid",
    reasons: [],
    confidence: 1.2,
    alternatives: [],
  };
  const card = decisionCard(d);
  assertEquals(card.valid, false);
});

Deno.test("why max 2 and trimming", () => {
  const d: Decision = {
    suggestion: "s",
    reasons: ["  r1  ", "  r2  ", "  r3  ", ""],
    confidence: 0.5,
    alternatives: [],
  };
  const card = decisionCard(d);
  assertEquals(card.why, "عشان r1، r2");
});

Deno.test("sure thresholds edges", () => {
  // 0.75 -> عالية
  let d: Decision = {
    suggestion: "s",
    reasons: [],
    confidence: 0.75,
    alternatives: [],
  };
  assertEquals(decisionCard(d).sure, "عالية");

  // 0.45 -> متوسطة
  d = {
    suggestion: "s",
    reasons: [],
    confidence: 0.45,
    alternatives: [],
  };
  assertEquals(decisionCard(d).sure, "متوسطة");

  // 0.44 -> ضعيفة
  d = {
    suggestion: "s",
    reasons: [],
    confidence: 0.44,
    alternatives: [],
  };
  assertEquals(decisionCard(d).sure, "ضعيفة");
});

Deno.test("alternatives dedupe and excluding the suggestion", () => {
  const d: Decision = {
    suggestion: "Apple",
    reasons: [],
    confidence: 0.5,
    alternatives: ["apple", "Apple", "Banana", "banana", "Cherry"],
  };
  const card = decisionCard(d);
  // "apple" and "Apple" are excluded (case-insensitive match with suggestion)
  // "banana" and "banana" deduped to one
  // "Cherry" included
  // Result: Banana, Cherry
  assertEquals(card.others, "أو ممكن: Banana أو Cherry");
});

Deno.test("others max 3", () => {
  const d: Decision = {
    suggestion: "s",
    reasons: [],
    confidence: 0.5,
    alternatives: ["a", "b", "c", "d", "e"],
  };
  const card = decisionCard(d);
  assertEquals(card.others, "أو ممكن: a أو b أو c");
});

Deno.test("none -> null", () => {
  const d: Decision = {
    suggestion: "s",
    reasons: [],
    confidence: 0.5,
    alternatives: [],
  };
  const card = decisionCard(d);
  assertEquals(card.why, null);
  assertEquals(card.others, null);
});
