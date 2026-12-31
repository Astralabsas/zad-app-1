// حكاية البيت الشهرية (ZAD_PLAN ٥.٢): القالب الاحتياطي بالأرقام بس، من غير أسامي تجار، والطول والمشاعر متسجلين.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { BUSY_DAY_OPTIONAL_MOMENTS, factsForModel, momentFallback, momentLimits, MONTHLY_STORY_MOMENT } from "./voiceMoments.ts";
import { MOMENT_EMOTION_RANGE, MOMENT_EMOTIONS } from "../_shared/zadVoice.ts";

const facts = {
  month: "2026-10", currency: "EGP", spent: 4100, last_month_spent: 3500, change_pct: 17, txn_count: 23,
  top_categories: [{ name: "البقالة", amount: 1800 }, { name: "الرعاية الصحية", amount: 1500 }],
  weeks: { count: 4, highest: { from: "2026-10-05", spent: 2228 }, lowest: { from: "2026-10-12", spent: 746 } }, // Mondays, as in SQL
  learned: ["البقالة غالباً يوم الأربعاء: 8 مرة في 3 أسابيع مختلفة من آخر ٨، يعني 50٪ من مرات البقالة."],
};

Deno.test("monthly story fallback: the month's numbers, the comparison, the weeks, one learned line", () => {
  const m = momentFallback(MONTHLY_STORY_MOMENT, facts);
  assertEquals(m.title, "حكاية البيت الشهر اللي فات");
  assertEquals(m.text.split("\n"), [
    "صرفت 4100 EGP الشهر اللي فات (اللي قبله 3500 EGP).",
    "أغلبها راح على البقالة: 1800 EGP.",
    "أغلى أسبوع 2228 EGP وأهداه 746 EGP.",
    "واتعلمت إن البقالة غالباً يوم الأربعاء: 8 مرة في 3 أسابيع مختلفة من آخر ٨، يعني 50٪ من مرات البقالة.",
    "الشهر الجاي: نبص على أكبر فئة سوا.",
  ]);
  assert(m.speech.includes("4100 EGP"));
});

Deno.test("monthly story fallback: a first month says no comparison and no week line it can't back", () => {
  const m = momentFallback(MONTHLY_STORY_MOMENT, { ...facts, last_month_spent: 0, weeks: { count: 1 }, learned: [] });
  assertEquals(m.text.split("\n")[0], "صرفت 4100 EGP الشهر اللي فات.");
  assert(!m.text.includes("أغلى أسبوع"));
  assert(!m.text.includes("اتعلمت"));
});

Deno.test("monthly story fallback: a month from pay day to pay day says its two days", () => {
  const { month: _month, ...rest } = facts;
  const m = momentFallback(MONTHLY_STORY_MOMENT, { ...rest, from: "2026-11-25", to: "2026-12-24" });
  assertEquals(m.text.split("\n")[0], "صرفت 4100 EGP من 25/11 لـ24/12 (اللي قبله 3500 EGP).");
});

Deno.test("monthly story: the quietest week is one of seven days, not the two left at the month's edge", () => {
  const { month: _month, ...rest } = facts;
  const told = (month: Record<string, string>, lowest: string) => {
    const f = { ...rest, ...month, weeks: { ...facts.weeks, lowest: { from: lowest, spent: 80 } } };
    const model = (factsForModel(f) as { weeks: { lowest?: unknown; highest?: unknown } }).weeks, text = momentFallback(MONTHLY_STORY_MOMENT, f).text;
    assert(model.highest && text.includes("أغلى أسبوع 2228 EGP"), text);
    assertEquals(!!model.lowest, text.includes("وأهداه 80 EGP"));
    return !!model.lowest;
  };
  const pay = { from: "2026-11-25", to: "2026-12-24" }, december = { month: "2026-12" };
  assertEquals([told(pay, "2026-12-21"), told(pay, "2026-11-25"), told(december, "2026-12-28"), told(december, "2026-12-01")], [false, false, false, false]);
  assertEquals([told(pay, "2026-12-14"), told(pay, "2026-11-30"), told(december, "2026-12-21"), told({ from: "2026-12-01", to: "2026-12-27" }, "2026-12-21")], [true, true, true, true]);
});

Deno.test("monthly story is registered: long like the weekly, warm voice, waits on a busy day", () => {
  assertEquals(momentLimits(MONTHLY_STORY_MOMENT), { text: 900, speech: 600 });
  assertEquals(MOMENT_EMOTIONS[MONTHLY_STORY_MOMENT], "warm");
  assert(MOMENT_EMOTION_RANGE[MONTHLY_STORY_MOMENT]?.includes("warm"));
  assert(BUSY_DAY_OPTIONAL_MOMENTS.has(MONTHLY_STORY_MOMENT));
});
