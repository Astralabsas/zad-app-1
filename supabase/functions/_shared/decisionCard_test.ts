import { assertEquals } from "jsr:@std/assert@1";
import { decisionCard } from "./decisionCard.ts";

Deno.test("invalid empty suggestion", () => {
  const res1 = decisionCard({
    suggestion: "",
    reasons: ["سبب"],
    confidence: 0.8,
    alternatives: ["بديل"],
  });
  assertEquals(res1, { title: "", why: null, sure: "ضعيفة", others: null, valid: false });

  const res2 = decisionCard({
    suggestion: "   ",
    reasons: [],
    confidence: 0.5,
    alternatives: [],
  });
  assertEquals(res2, { title: "", why: null, sure: "ضعيفة", others: null, valid: false });
});

Deno.test("invalid confidence (NaN, -0.1, 1.2)", () => {
  const base = { suggestion: "خيار", reasons: [], alternatives: [] };
  
  assertEquals(decisionCard({ ...base, confidence: NaN }), {
    title: "",
    why: null,
    sure: "ضعيفة",
    others: null,
    valid: false,
  });

  assertEquals(decisionCard({ ...base, confidence: -0.1 }), {
    title: "",
    why: null,
    sure: "ضعيفة",
    others: null,
    valid: false,
  });

  assertEquals(decisionCard({ ...base, confidence: 1.2 }), {
    title: "",
    why: null,
    sure: "ضعيفة",
    others: null,
    valid: false,
  });
});

Deno.test("why max 2 and trimming", () => {
  const res = decisionCard({
    suggestion: "القرار الأول",
    reasons: ["  السبب الأول  ", "", "السبب الثاني", "السبب الثالث"],
    confidence: 0.8,
    alternatives: [],
  });
  assertEquals(res.why, "عشان السبب الأول، السبب الثاني");
});

Deno.test("sure thresholds edges (0.75, 0.45, 0.44)", () => {
  const base = { suggestion: "فكرة", reasons: [], alternatives: [] };

  assertEquals(decisionCard({ ...base, confidence: 0.75 }).sure, "عالية");
  assertEquals(decisionCard({ ...base, confidence: 0.9 }).sure, "عالية");
  assertEquals(decisionCard({ ...base, confidence: 0.45 }).sure, "متوسطة");
  assertEquals(decisionCard({ ...base, confidence: 0.74 }).sure, "متوسطة");
  assertEquals(decisionCard({ ...base, confidence: 0.44 }).sure, "ضعيفة");
  assertEquals(decisionCard({ ...base, confidence: 0.1 }).sure, "ضعيفة");
});

Deno.test("alternatives dedupe and excluding the suggestion", () => {
  const res = decisionCard({
    suggestion: "شاي",
    reasons: [],
    confidence: 0.8,
    alternatives: ["شاي", "  شاي  ", "قهوة", "قهوة", "عصير"],
  });
  assertEquals(res.others, "أو ممكن: قهوة أو عصير");
});

Deno.test("others max 3", () => {
  const res = decisionCard({
    suggestion: "خيار أ",
    reasons: [],
    confidence: 0.8,
    alternatives: ["خيار ب", "خيار ج", "خيار د", "خيار هـ"],
  });
  assertEquals(res.others, "أو ممكن: خيار ب أو خيار ج أو خيار د");
});

Deno.test("none -> null for why and others", () => {
  const res = decisionCard({
    suggestion: "مقترح",
    reasons: ["   ", ""],
    confidence: 0.5,
    alternatives: ["مقترح", "   "],
  });
  assertEquals(res.why, null);
  assertEquals(res.others, null);
  assertEquals(res.valid, true);
  assertEquals(res.title, "مقترح");
});
