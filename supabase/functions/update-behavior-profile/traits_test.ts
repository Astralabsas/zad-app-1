import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  behaviourTraits,
  commitmentTraits,
  consumptionTraits,
  type Reading,
  seasonTraits,
  spendPatternTraits,
  transportMode,
  transportTraits,
  type TwinTxn,
  weeklyRhythmTraits,
} from "./traits.ts";
import { stapleTraits } from "./staples.ts";

const TZ = "Africa/Cairo";
const DAY = 86_400_000;
// الخميس ٣ ديسمبر ٢٠٢٦.
const NOW = Date.parse("2026-12-03T12:00:00Z");
const ago = (days: number) => new Date(NOW - days * DAY).toISOString();
const tx = (days: number, amount: number, merchant: string | null, category: string | null = null, more: Partial<TwinTxn> = {}): TwinTxn => ({
  created_at: ago(days), amount, merchant_name: merchant, title: null, category, is_expense: true, txn_kind: "expense", ...more,
});

// لبن: بيتشرى ٤ كل ٤ أيام وبيخلص قبل الشرا الجاي = ١ في اليوم.
const milk = (from: number, buys: number, size: number): Reading[] =>
  Array.from({ length: buys }, (_, i) => [
    { user_id: "u", item_name: "لبن", qty: size, observed_at: ago(from - i * 4), source: "purchase" },
    { user_id: "u", item_name: "لبن", qty: 0, observed_at: ago(from - i * 4 - 3), source: "manual" },
  ]).flat();
const staplesOf = (readings: Reading[]) => stapleTraits(readings.filter((r) => r.source === "purchase"), [], NOW);

Deno.test("consumption: the rate comes from stock going down, with its evidence", () => {
  const readings = milk(31, 8, 3);
  const [t] = consumptionTraits(readings, staplesOf(readings), [{ item_name: "لبن", unit: "لتر" }], TZ, NOW);
  assertEquals(t.value, { item: "لبن", per_week: 7, unit: "لتر", from: "use", last_seen: "2026-12-03", cycle_days: 7 });
  assertEquals([t.evidence_count, t.window_days, t.confidence], [8, 120, 1]);
});

Deno.test("consumption: a changed rate weakens the trait, then drops it", () => {
  const old = milk(60, 8, 3);
  const rate = (recent: number) => {
    const readings = [...old, ...milk(27, recent, 9)];
    return consumptionTraits(readings, staplesOf(readings), [], TZ, NOW)[0];
  };
  assert(rate(3).confidence < rate(0).confidence);
  assertEquals(rate(6), undefined);
});

Deno.test("consumption: purchases only is a weaker estimate; two samples or a non-staple is nothing", () => {
  const buys = [20, 16, 12, 8, 4].map((d, i) => ({ user_id: "u", item_name: "رز", qty: 2 * (i + 1), observed_at: ago(d), source: "purchase" }));
  const [t] = consumptionTraits(buys, staplesOf(buys), [], TZ, NOW);
  assertEquals([t.value.from, t.value.per_week, t.value.unit, t.confidence], ["repurchase", 3.5, null, 0.53]);
  assertEquals(consumptionTraits(buys.slice(0, 3), staplesOf(buys), [], TZ, NOW), []);
  assertEquals(consumptionTraits(buys, [], [], TZ, NOW), []);
});

// ٢٠٢٦-١١-٢٧ جمعة = ٦ أيام قبل NOW.
const fridays = (from: number, n: number) => Array.from({ length: n }, (_, i) => ({ observed_at: ago(from + i * 7) }));

Deno.test("weekly rhythm: the day purchases repeat on", () => {
  const [t, ...rest] = weeklyRhythmTraits(fridays(6, 10), [], TZ, NOW);
  assertEquals(rest, []);
  assertEquals([t.key, t.value.weekday, t.value.days_total, t.value.last_seen, t.evidence_count, t.confidence], [
    "d5", 5, 10, "2026-11-27", 10, 0.83,
  ]);
});

Deno.test("weekly rhythm: weakens as the habit moves, then goes; too little or spread out is nothing", () => {
  const moved = (n: number) => weeklyRhythmTraits([...fridays(6 + n * 7, 12 - n), ...fridays(2, n)], [], TZ, NOW);
  const friday = (n: number) => moved(n).find((t) => t.key === "d5")?.confidence ?? 0;
  assert(friday(0) > friday(6) && friday(6) > friday(9));
  assertEquals(friday(9), 0);
  assertEquals(weeklyRhythmTraits(fridays(6, 7), [], TZ, NOW), []);
  assertEquals(weeklyRhythmTraits(Array.from({ length: 20 }, (_, i) => ({ observed_at: ago(i * 3 + 1) })), [], TZ, NOW), []);
});

/** مشترى بقالة في ١٥ كل شهر لمدة ٣٢ شهر، والصيف بالقيمة اللي في summer(year). */
const years = (summer: (year: number) => number): TwinTxn[] =>
  Array.from({ length: 32 }, (_, i) => {
    const d = new Date(Date.UTC(2024, 3 + i, 15, 10));
    const month = d.getUTCMonth() + 1;
    return tx((NOW - d.getTime()) / DAY, month >= 6 && month <= 8 ? summer(d.getUTCFullYear()) : 1000, "سوبر ماركت", "البقالة");
  });

Deno.test("season: needs the same season high in two years, and the latest one", () => {
  const [t, ...rest] = seasonTraits(years(() => 1500), TZ, NOW);
  assertEquals(rest, []);
  assertEquals([t.key, t.value.extra_pct, t.value.last_seen, t.evidence_count, t.confidence], ["summer", 50, "2026-08-31", 3, 1]);
  assertEquals(seasonTraits(years((y) => y === 2026 ? 1500 : 1000), TZ, NOW), [], "one summer is not a season");
  assertEquals(seasonTraits(years((y) => y === 2026 ? 1000 : 1500), TZ, NOW), [], "this summer was normal");
  assert(seasonTraits(years((y) => y === 2024 ? 1000 : 1500), TZ, NOW)[0].confidence < 1);
});

Deno.test("transport: what the words mean", () => {
  const mode = (merchant: string, category: string | null = null) => transportMode({ merchant_name: merchant, title: null, category });
  assertEquals(mode("محطة بنزين التعاون"), "fuel");
  assertEquals(mode("ADNOC", "الوقود"), "fuel");
  assertEquals(mode("Uber *Trip"), "ride");
  assertEquals(mode("أوبر"), "ride");
  assertEquals(mode("كريم", "المواصلات"), "ride");
  assertEquals(mode("مترو الأنفاق", "المواصلات"), "transit");
  assertEquals(mode("تذكرة القطار"), "transit");
  assertEquals(mode("Uber Eats"), null);
  assertEquals(mode("Careem Food"), null);
  assertEquals(mode("كريم شعر"), null);
  assertEquals(mode("مترو ماركت", "البقالة"), null);
  assertEquals(mode("Metro"), null);
  assertEquals(mode("موقف", "المواصلات"), null);
});

Deno.test("transport: a pattern needs four days; it weakens when rides thin out and goes when they stop", () => {
  const rides = (days: number[]) => transportTraits(days.map((d) => tx(d, 60, "Uber", "المواصلات")), TZ, NOW);
  const weekly = [3, 10, 17, 24, 31, 38, 45, 52, 59];
  const [t] = rides(weekly);
  assertEquals([t.key, t.value.per_month, t.evidence_count, t.confidence, t.value.cycle_days], ["ride", 5, 9, 1, 14]);
  assert(rides([20, 31, 38, 45, 52, 59])[0].confidence < 0.6);
  assertEquals(rides([38, 45, 52, 59, 66]), []);
  assertEquals(rides([3, 10, 17]), []);
});

Deno.test("commitments: monthly, same payee, about the same amount", () => {
  const paid = (days: number[], amounts: number[] = []) => days.map((d, i) => tx(d, amounts[i] ?? 300, "شركة النت", "الفواتير"));
  const [t] = commitmentTraits(paid([5, 35, 66, 96, 127]), TZ, NOW);
  assertEquals(t.value, { name: "شركة النت", amount: 300, last_seen: "2026-11-28", cycle_days: 35 });
  assertEquals([t.evidence_count, t.window_days, t.confidence], [5, 200, 1]);
  assertEquals(commitmentTraits(paid([5, 35]), TZ, NOW), [], "two is not a habit");
  assertEquals(commitmentTraits(paid([60, 90, 121]), TZ, NOW), [], "it stopped");
  assertEquals(commitmentTraits(paid([5, 35, 66], [100, 300, 900]), TZ, NOW), [], "amounts differ");
  assertEquals(commitmentTraits(paid([5, 12, 19, 26, 33]), TZ, NOW), [], "weekly is not monthly");
  // السعر اتغيّر: الثقة بتقل.
  assertEquals(commitmentTraits(paid([5, 35, 66, 96, 127], [450, 300, 300, 300, 300]), TZ, NOW)[0].confidence, 0.8);
});

Deno.test("commitments: never health, groceries, transport, transfers or income", () => {
  const monthly = (merchant: string, category: string | null, more: Partial<TwinTxn> = {}) =>
    commitmentTraits([5, 35, 66, 96].map((d) => tx(d, 200, merchant, category, more)), TZ, NOW);
  assertEquals(monthly("صيدلية العزبي", null), []);
  assertEquals(monthly("عيادة د. سامي", "أخرى"), []);
  assertEquals(monthly("مركز النور", "الرعاية الصحية"), []);
  assertEquals(monthly("هايبر وان", "البقالة"), []);
  assertEquals(monthly("Uber", "المواصلات"), []);
  assertEquals(monthly("أحمد", "تحويلات", { txn_kind: "transfer" }), []);
  assertEquals(monthly("المرتب", null, { is_expense: false }), []);
  assertEquals(monthly("النادي", "أخرى").length, 1);
});

Deno.test("a source that could not be read leaves its traits alone", () => {
  const all = { txns: [], purchases: [], readings: [], pantry: [], staples: [] };
  assertEquals(behaviourTraits(all, TZ, NOW).kinds, ["consumption", "weekly_rhythm", "season_rhythm", "commitment", "transport", "spend_pattern"]);
  assertEquals(behaviourTraits({ ...all, txns: null }, TZ, NOW).kinds, ["consumption"]);
  assertEquals(behaviourTraits({ ...all, readings: null, purchases: null }, TZ, NOW).kinds, ["season_rhythm", "commitment", "transport", "spend_pattern"]);
  assertEquals(behaviourTraits(all, TZ, NOW).rows, []);
});

Deno.test("spend patterns: usual store, small repeats, heavy weekday; health and transfers left out", () => {
  const at = (daysAgo: number, amount: number, merchant: string, category: string, txn_kind = "expense") => ({
    created_at: new Date(NOW - daysAgo * 86_400_000).toISOString(), amount, merchant_name: merchant, category, title: null,
    is_expense: true, txn_kind,
  });
  const txns = [
    ...[1, 8, 15, 22, 29, 36].map((d) => at(d, 400, "سوق البيت", "البقالة")),
    ...[2, 5, 9, 12, 16, 19, 23, 26].map((d) => at(d, 30, "قهوة الناصية", "المطاعم")),
    ...[3, 6, 10, 13, 17, 20, 24, 27].map((d) => at(d, 30, "صيدلية الشفا", "الصحة")),
    ...[4, 7, 11, 14, 18, 21, 25, 28].map((d) => at(d, 30, "حساب تاني", "تحويل", "transfer")),
  ];
  const rows = spendPatternTraits(txns, TZ, NOW);
  assertEquals(rows.map((r) => r.value.type).sort(), ["small", "store", "weekday"]);
  assertEquals(rows.find((r) => r.value.type === "store")?.value.name, "سوق البيت");
  assertEquals(rows.find((r) => r.value.type === "small")?.value.name, "قهوة الناصية");
  assertEquals(rows.every((r) => r.evidence_count >= 4 && r.window_days === 90), true);
  assertEquals(spendPatternTraits(txns.slice(0, 5), TZ, NOW), []);
});
