import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  decideForecastReport,
  REPORT_GAP_MS,
  verdict,
} from "./forecastReport.ts";

const NOW = new Date("2026-11-30T06:00:00Z");
const c = (judged: number, pct: number | null, nominal = 60) => ({
  judged,
  covered: 0,
  coverage_pct: pct,
  nominal_pct: nominal,
  enough: judged >= 5,
});

Deno.test("verdict: not enough judgements is never a number to act on", () => {
  assertEquals(verdict(c(4, 100)), "not_enough");
  assertEquals(verdict(c(10, 62)), "ok");
  assertEquals(verdict(c(10, 40)), "too_narrow");
  assertEquals(verdict(c(10, 90)), "too_wide");
  assertEquals(verdict(c(10, 75)), "ok", "exactly 15 points off is still fine");
});

Deno.test("report: one line per judged kind, honest about thin data", () => {
  const d = decideForecastReport(
    { weekly_spend: c(12, 40), runs_out: c(3, 100, 50) },
    NOW,
    null,
  );
  assertEquals(d.send, true);
  assertStringIncludes(d.message, "صرف الأسبوع: 40٪");
  assertStringIncludes(d.message, "النطاق ضيق");
  assertStringIncludes(d.message, "هيخلص: 3 حكم بس");
});

Deno.test("report: month and side-income kinds get Arabic labels, not raw keys", () => {
  const d = decideForecastReport(
    { month_spend: c(6, 62), side_income: c(2, 50) },
    NOW,
    null,
  );
  assertEquals(d.send, true);
  assertStringIncludes(d.message, "صرف الشهر: 62٪");
  assertStringIncludes(d.message, "فلوس جانبية: 2 حكم بس");
  assertEquals(d.message.includes("month_spend"), false);
  assertEquals(d.message.includes("side_income"), false);
});

Deno.test("report: nothing judged => nothing sent; sent within 6 days => not again", () => {
  assertEquals(decideForecastReport({}, NOW, null).reason, "no_data");
  assertEquals(decideForecastReport(null, NOW, null).send, false);
  assertEquals(
    decideForecastReport({ weekly_spend: c(0, null) }, NOW, null).reason,
    "no_data",
  );
  const again = decideForecastReport(
    { weekly_spend: c(9, 60) },
    NOW,
    new Date(NOW.getTime() - REPORT_GAP_MS + 60_000),
  );
  assertEquals([again.send, again.reason], [false, "sent_recently"]);
  assertEquals(
    decideForecastReport(
      { weekly_spend: c(9, 60) },
      NOW,
      new Date(NOW.getTime() - REPORT_GAP_MS),
    ).send,
    true,
  );
});
