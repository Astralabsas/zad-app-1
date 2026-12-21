import { assertEquals } from "jsr:@std/assert@1";
import { approvalHeadroom } from "./approvalHeadroom.ts";

Deno.test("approvalHeadroom - basic case with currency and days", () => {
  const result = approvalHeadroom(30, {
    available: 1000,
    daily_left: null,
    days_left: 10,
    currency: "EGP",
  });
  assertEquals(result, {
    line: "بعد الشرا يفضل 970 EGP لـ10 يوم",
    tight: false,
  });
});

Deno.test("approvalHeadroom - over budget", () => {
  const result = approvalHeadroom(1200, {
    available: 1000,
    daily_left: null,
    days_left: 10,
    currency: "EGP",
  });
  assertEquals(result, {
    line: "المبلغ ده أكتر من المتاح بـ200 EGP",
    tight: true,
  });
});

Deno.test("approvalHeadroom - tight due to daily limit", () => {
  const result = approvalHeadroom(30, {
    available: 1000,
    daily_left: 20,
    days_left: 10,
    currency: "EGP",
  });
  assertEquals(result?.tight, true);
});

Deno.test("approvalHeadroom - null available returns null", () => {
  const result = approvalHeadroom(30, {
    available: null,
    daily_left: null,
    days_left: 10,
    currency: "EGP",
  });
  assertEquals(result, null);
});

Deno.test("approvalHeadroom - invalid amount returns null", () => {
  assertEquals(
    approvalHeadroom(0, {
      available: 1000,
      daily_left: null,
      days_left: 10,
      currency: "EGP",
    }),
    null,
  );
  assertEquals(
    approvalHeadroom(NaN, {
      available: 1000,
      daily_left: null,
      days_left: 10,
      currency: "EGP",
    }),
    null,
  );
});

Deno.test("approvalHeadroom - null currency formatting", () => {
  const result = approvalHeadroom(30, {
    available: 1000,
    daily_left: null,
    days_left: 10,
    currency: null,
  });
  assertEquals(result?.line, "بعد الشرا يفضل 970 لـ10 يوم");
});

Deno.test("approvalHeadroom - no days left", () => {
  const result = approvalHeadroom(30, {
    available: 1000,
    daily_left: null,
    days_left: null,
    currency: "EGP",
  });
  assertEquals(result?.line, "بعد الشرا يفضل 970 EGP");
});

Deno.test("spending exactly what is left is not tight", () => {
  const r = approvalHeadroom(100, {
    available: 100,
    daily_left: 100,
    days_left: 5,
    currency: "EGP",
  });
  assertEquals(r, { line: "بعد الشرا يفضل 0 EGP لـ5 يوم", tight: false });
});
