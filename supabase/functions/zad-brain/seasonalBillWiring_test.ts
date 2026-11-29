// P4.4/P4.7 توصيل: الفلاجين مقفولين افتراضياً والسلوك القديم بالظبط، ولما يتفتحوا الرقم له مصدر (حارس الأرقام).
// كل البيانات هنا اصطناعية (مش من حسابات حية، ومفيش تعريفة ولا أسعار حقيقية).

import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { checkNumbers } from "../_shared/or/numberGuard.ts";
import { pantryForecast } from "../_shared/or/pantryForecast.ts";
import { billAnomalies, billNote, type BillTxn } from "./billAnomaly.ts";
import { calibratedTsbOn, seasonalBaseline, seasonalBillsOn } from "./seasonalBillWiring.ts";

const TZ = "Africa/Cairo";
const bill = (month: string, amount: number): BillTxn => ({
  amount, is_expense: true, txn_kind: "expense", category: "الفواتير", title: "فاتورة — كهرباء جنوب القاهرة",
  merchant_name: null, currency: "EGP", created_at: `${month}-12T10:00:00Z`,
});
const run = (txns: BillTxn[], thisMonth: string, seasonal?: boolean) =>
  billAnomalies(txns, { thisMonth, timeZone: TZ, currency: "EGP", ...(seasonal === undefined ? {} : { seasonal }) });

// صيف عالي (٤–١٠) وشتا واطي، سنة كاملة 2025-02..2026-01 (اصطناعي).
const SUMMER = new Set(["04", "05", "06", "07", "08", "09", "10"]);
const year: BillTxn[] = [];
for (let i = 0; i < 12; i++) {
  const mo = ((1 + i) % 12) + 1; // 2025-02 .. 2026-01
  const y = mo >= 2 ? 2025 : 2026;
  const mm = String(mo).padStart(2, "0");
  year.push(bill(`${y}-${mm}`, SUMMER.has(mm) ? 900 : 300));
}

Deno.test("الفلاجين مقفولين افتراضياً (غياب/صفر/كلام تاني)", () => {
  assertEquals(seasonalBillsOn(() => undefined), false);
  assertEquals(calibratedTsbOn(() => undefined), false);
  for (const v of ["0", "false", "off", "yes", ""]) {
    assertEquals(seasonalBillsOn(() => v), false);
    assertEquals(calibratedTsbOn(() => v), false);
  }
  assertEquals(seasonalBillsOn(() => "1"), true);
  assertEquals(calibratedTsbOn(() => "true"), true);
});

Deno.test("مقفول: النتيجة والملاحظة زي القديم بالظبط (seasonal غايبة = false)", () => {
  const txns = [...year, bill("2026-02", 520)];
  const base = run(txns, "2026-02");
  assertEquals(run(txns, "2026-02", false), base);
  assert(base.every((a) => a.basis === undefined));
  for (const a of base) assertStringIncludes(billNote(a, "EGP").detail, "وسيط");
});

Deno.test("مفتوح: شتا ٥٢٠ شاذة قصاد موسمها (٣٠٠)، والوسيط القديم كان بيفوّتها", () => {
  const txns = [...year, bill("2026-02", 520)];
  // الصيف ٧ شهور من ١٢ فالوسيط ٩٠٠ والقديم مابيشوفش ٥٢٠ (شتا) غريبة.
  const old = run(txns, "2026-02", false);
  const neu = run(txns, "2026-02", true);
  assertEquals(old.length, 0);
  assertEquals(neu.length, 1);
  assertEquals(neu[0].basis, "seasonal");
  assert(neu[0].baseline < 400, `baseline ${neu[0].baseline}`);
});

Deno.test("مفتوح: صيف عالي عادي مش شاذ (الموسم)", () => {
  const txns = [...year, bill("2026-07", 920)];
  assertEquals(run(txns, "2026-07", true), []);
});

Deno.test("مفتوح من غير نفس الشهر السنة اللي فاتت: الوسيط القديم بالظبط", () => {
  const short = [bill("2026-05", 900), bill("2026-06", 950), bill("2026-07", 880), bill("2026-08", 920), bill("2026-10", 1500)];
  assertEquals(run(short, "2026-10", true), run(short, "2026-10", false));
});

Deno.test("seasonalBaseline: null لتاريخ قصير، رقم موجب لتاريخ سنة", () => {
  assertEquals(seasonalBaseline([["2026-01", 100], ["2026-02", 100]], "2026-03"), null);
  const months = year.map((t) => [t.created_at.slice(0, 7), t.amount!] as const);
  const p = seasonalBaseline(months, "2026-02")!;
  assert(p > 0 && p < 400);
});

Deno.test("حارس الأرقام: كل رقم في ملاحظة الموسم مصدره المحرك", () => {
  const [a] = run([...year, bill("2026-02", 520)], "2026-02", true);
  const note = billNote(a, "EGP").detail;
  assertStringIncludes(note, "المتوقع للشهر ده");
  const pct = Math.round((a.amount / a.baseline - 1) * 100);
  const allowed = [a.amount, a.baseline, a.months, pct, a.lastYear ?? 0, 2026]; // 2026 = سنة الشهر المعروض
  assertEquals(checkNumbers(note, allowed).unknown, []);
});

Deno.test("pantryForecast: calibrate مقفول (أو غايب) = نفس القديم بالظبط", () => {
  const now = Date.parse("2026-11-29T12:00:00Z");
  const readings = [] as { qty: number; at: string }[];
  for (let d = 40; d >= 0; d--) readings.push({ qty: 20 - (40 - d) * 0.4 + (d % 5 === 0 ? 3 : 0), at: new Date(now - d * 86_400_000).toISOString() });
  assertEquals(pantryForecast(6, readings, 0.5, now, false), pantryForecast(6, readings, 0.5, now));
});
