import { assertEquals } from "jsr:@std/assert@1";
import { buyTalk } from "./buyTalk.ts";

Deno.test("price <= 0 returns immediate now with free money", () => {
  const res = buyTalk(0, { free: 1000, monthlySaving: 100, emergencyMin: 500 });
  assertEquals(res, {
    verdict: "now",
    monthsToSave: null,
    afterFree: 1000,
    lines: ["ده مش محتاج فلوس."],
  });
});

Deno.test("verdict now when remaining money is above emergency min", () => {
  const res = buyTalk(200, { free: 1000, monthlySaving: 100, emergencyMin: 500 });
  assertEquals(res, {
    verdict: "now",
    monthsToSave: null,
    afterFree: 800,
    lines: [
      "لو اشتريته النهارده يفضل معاك ٨٠٠.",
      "ويفضل فوق حد الطوارئ (٥٠٠).",
    ],
  });
});

Deno.test("verdict wait with ceil calculation", () => {
  const res = buyTalk(350, { free: 100, monthlySaving: 100, emergencyMin: 50 });
  // needed = 350 - (100 - 50) = 300, 300 / 100 = 3 months
  assertEquals(res, {
    verdict: "wait",
    monthsToSave: 3,
    afterFree: -250,
    lines: [
      "لو اشتريته النهارده هتبقى ناقص ٢٥٠.",
      "لو حوّشت ١٠٠ في الشهر توصله في ٣ شهر.",
    ],
  });
});

Deno.test("verdict wait with minimum 1 month", () => {
  const res = buyTalk(110, { free: 100, monthlySaving: 1000, emergencyMin: 50 });
  // needed = 110 - 50 = 60, ceil(60 / 1000) = 1 month
  assertEquals(res, {
    verdict: "wait",
    monthsToSave: 1,
    afterFree: -10,
    lines: [
      "لو اشتريته النهارده هتبقى ناقص ١٠.",
      "لو حوّشت ١٠٠٠ في الشهر توصله في ١ شهر.",
    ],
  });
});

Deno.test("verdict stretch when no monthly savings available", () => {
  const res = buyTalk(1000, { free: 500, monthlySaving: 0, emergencyMin: 500 });
  assertEquals(res, {
    verdict: "stretch",
    monthsToSave: null,
    afterFree: -500,
    lines: [
      "لو اشتريته النهارده هتبقى ناقص ٥٠٠.",
      "مفيش توفير شهري دلوقتي، فالأحسن نأجله أو ندوّر على بديل أرخص.",
    ],
  });
});

Deno.test("negative afterFree wording formatting", () => {
  const res = buyTalk(600, { free: 200, monthlySaving: 0, emergencyMin: 100 });
  assertEquals(res.afterFree, -400);
  assertEquals(res.lines[0], "لو اشتريته النهارده هتبقى ناقص ٤٠٠.");
});

Deno.test("cents exactness for 0.1 + 0.2 floating point issues", () => {
  const res = buyTalk(0.1, { free: 0.3, monthlySaving: 0.1, emergencyMin: 0.1 });
  assertEquals(res.afterFree, 0.2);
  assertEquals(res.verdict, "now");
});

Deno.test("Arabic-Indic digits mapping across all digits 0-9", () => {
  const res = buyTalk(123456789, { free: 234567890, monthlySaving: 10, emergencyMin: 10 });
  assertEquals(res.lines[0], "لو اشتريته النهارده يفضل معاك ١١١١١١١٠١.");
});
