import { assertEquals } from "jsr:@std/assert@1";
import { unexplainedGap } from "./unexplainedGap.ts";

Deno.test("no txns, no change", () => {
  const result = unexplainedGap(100, 100, [], "2025-01-01T00:00:00Z");
  assertEquals(result, { gap: 0, direction: "none", question: null });
});

Deno.test("float case 0.1+0.2 style amounts stay exact", () => {
  const txns = [
    { amount: 0.1, at: "2025-01-01T10:00:00Z" },
    { amount: 0.2, at: "2025-01-01T11:00:00Z" },
  ];
  const result = unexplainedGap(0, 0.3, txns, "2025-01-01T00:00:00Z", 0);
  assertEquals(result, { gap: 0, direction: "none", question: null });
});

Deno.test("txns before since ignored", () => {
  const txns = [
    { amount: 50, at: "2025-01-01T10:00:00Z" },
    { amount: 20, at: "2025-01-02T10:00:00Z" },
  ];
  const result = unexplainedGap(100, 120, txns, "2025-01-02T00:00:00Z", 5);
  assertEquals(result, { gap: 0, direction: "none", question: null });
});

Deno.test("within tolerance", () => {
  const result = unexplainedGap(100, 104, [], "2025-01-01T00:00:00Z", 5);
  assertEquals(result, { gap: 4, direction: "none", question: null });
});

Deno.test("more", () => {
  const result = unexplainedGap(100, 150, [], "2025-01-01T00:00:00Z", 5);
  assertEquals(result, {
    gap: 50,
    direction: "more",
    question: "فيه ٥٠ زيادة في الرصيد مش متسجلة، جت منين؟",
  });
});

Deno.test("less", () => {
  const result = unexplainedGap(200, 100, [], "2025-01-01T00:00:00Z", 5);
  assertEquals(result, {
    gap: -100,
    direction: "less",
    question: "فيه ١٠٠ ناقصة من الرصيد مش متسجلة، اتصرفت في إيه؟",
  });
});

Deno.test("whole vs fractional formatting", () => {
  const wholeResult = unexplainedGap(0, 150, [], "2025-01-01T00:00:00Z", 0);
  assertEquals(wholeResult.question, "فيه ١٥٠ زيادة في الرصيد مش متسجلة، جت منين؟");

  const fractionalResult = unexplainedGap(0, 12.5, [], "2025-01-01T00:00:00Z", 0);
  assertEquals(fractionalResult.question, "فيه ١٢٫٥٠ زيادة في الرصيد مش متسجلة، جت منين؟");
});

Deno.test("custom tolerance 0", () => {
  const result = unexplainedGap(100, 100.01, [], "2025-01-01T00:00:00Z", 0);
  assertEquals(result, {
    gap: 0.01,
    direction: "more",
    question: "فيه ٠٫٠١ زيادة في الرصيد مش متسجلة، جت منين؟",
  });
});
