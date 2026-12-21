import { assertEquals } from "jsr:@std/assert";
import { tally, lessonLine, type Done } from "./outcomeLesson.ts";

const NOW = Date.parse("2024-01-01T00:00:00Z");

Deno.test("tally: grouping and sort", () => {
  const rows: Done[] = [
    { domain: "b", outcome: "good", at: "2023-12-31T00:00:00Z" },
    { domain: "b", outcome: "bad", at: "2023-12-30T00:00:00Z" },
    { domain: "a", outcome: "good", at: "2023-12-29T00:00:00Z" },
    { domain: "a", outcome: "good", at: "2023-12-28T00:00:00Z" },
    { domain: "a", outcome: "bad", at: "2023-12-27T00:00:00Z" },
  ];
  const res = tally(rows, NOW);
  assertEquals(res.length, 2);
  // a has 3 tries, b has 2 tries. a should be first.
  assertEquals(res[0].domain, "a");
  assertEquals(res[0].tries, 3);
  assertEquals(res[0].good, 2);
  assertEquals(res[0].bad, 1);
  assertEquals(res[0].rate, 2 / 3);

  assertEquals(res[1].domain, "b");
  assertEquals(res[1].tries, 2);
  assertEquals(res[1].good, 1);
  assertEquals(res[1].bad, 1);
  assertEquals(res[1].rate, 0.5);
});

Deno.test("tally: sort by domain asc if tries equal", () => {
  const rows: Done[] = [
    { domain: "z", outcome: "good", at: "2023-12-31T00:00:00Z" },
    { domain: "a", outcome: "good", at: "2023-12-31T00:00:00Z" },
  ];
  const res = tally(rows, NOW);
  assertEquals(res[0].domain, "a");
  assertEquals(res[1].domain, "z");
});

Deno.test("tally: window and future exclusion", () => {
  const rows: Done[] = [
    // Valid
    { domain: "a", outcome: "good", at: "2023-12-31T00:00:00Z" },
    // Too old (default window 365 days, cutoff is 2023-01-01)
    { domain: "a", outcome: "good", at: "2022-12-31T23:59:59Z" },
    // Future
    { domain: "a", outcome: "good", at: "2024-01-01T00:00:01Z" },
    // Unparsable
    { domain: "a", outcome: "good", at: "not-a-date" },
  ];
  const res = tally(rows, NOW);
  assertEquals(res.length, 1);
  assertEquals(res[0].domain, "a");
  assertEquals(res[0].tries, 1);
});

Deno.test("tally: neutral counts in tries but not in rate", () => {
  const rows: Done[] = [
    { domain: "a", outcome: "good", at: "2023-12-31T00:00:00Z" },
    { domain: "a", outcome: "neutral", at: "2023-12-30T00:00:00Z" },
    { domain: "a", outcome: "neutral", at: "2023-12-29T00:00:00Z" },
  ];
  const res = tally(rows, NOW);
  assertEquals(res.length, 1);
  assertEquals(res[0].tries, 3);
  assertEquals(res[0].good, 1);
  assertEquals(res[0].bad, 0);
  assertEquals(res[0].rate, 1); // 1 / (1 + 0)
});

Deno.test("lessonLine: null if tries < 3", () => {
  const t = { domain: "a", tries: 2, good: 2, bad: 0, rate: 1 };
  assertEquals(lessonLine(t), null);
});

Deno.test("lessonLine: null if good + bad < 3", () => {
  const t = { domain: "a", tries: 5, good: 2, bad: 0, rate: 1 };
  assertEquals(lessonLine(t), null);
});

Deno.test("lessonLine: good branch (rate >= 0.67)", () => {
  // 2 of 3 is 0.666... which is < 0.67, so null.
  // 3 of 4 is 0.75 which is >= 0.67.
  const t = { domain: "coding", tries: 4, good: 3, bad: 1, rate: 0.75 };
  assertEquals(lessonLine(t), "اللي بتعمله في coding بينفع غالباً (3 من 4)");
});

Deno.test("lessonLine: boundary 0.67 (2 of 3 is null)", () => {
  const t = { domain: "coding", tries: 3, good: 2, bad: 1, rate: 2 / 3 };
  assertEquals(lessonLine(t), null);
});

Deno.test("lessonLine: bad branch (rate <= 0.33)", () => {
  // 1 of 3 is 0.333... which is > 0.33, so null.
  // 0 of 3 is 0 which is <= 0.33.
  const t = { domain: "gym", tries: 3, good: 0, bad: 3, rate: 0 };
  assertEquals(lessonLine(t), "gym: آخر مرات ماجابتش نتيجة (3 من 3)، نجرب طريقة تانية؟");
});

Deno.test("lessonLine: boundary 0.33 (1 of 3 is null)", () => {
  const t = { domain: "gym", tries: 3, good: 1, bad: 2, rate: 1 / 3 };
  assertEquals(lessonLine(t), null);
});

Deno.test("lessonLine: middle range is null", () => {
  const t = { domain: "a", tries: 4, good: 2, bad: 2, rate: 0.5 };
  assertEquals(lessonLine(t), null);
});
