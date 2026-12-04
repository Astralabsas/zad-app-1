// P4.4/P4.5/P4.7 backtest على **بيانات اصطناعية** (seed ثابت، مش من حسابات حية، ومفيش أسعار ولا تعريفات حقيقية).
// الأرقام هنا بتثبت إن الكود شغال ومحافظ على مقارنة عادلة بس؛ **مش** دليل إن «الجديد أحسن من الحالي» على بيوت حقيقية
// (بوابة ٤ لسه مفتوحة: محتاجة بيانات حقيقية ومقارنة بالمحرك الشغال).

import { assert, assertEquals } from "jsr:@std/assert@1";
import { backtest, type BacktestEvent, compareBacktests, generateHousehold, seededRng } from "./backtest.ts";
import { MIN_PEER_GROUP, peerBaseline, seasonalPredictor } from "./seasonMultipliers.ts";
import { calibratedTsbParams, MIN_CALIBRATION_DAYS } from "./tsbCalibration.ts";
import { TSB_DEFAULTS } from "./tsb.ts";
import { predictUtilityBill } from "./utilityBills.ts";

const SEASON = [0.6, 0.6, 0.7, 0.9, 1.2, 1.5, 1.6, 1.5, 1.2, 0.9, 0.7, 0.6];

/** فاتورة شهرية اصطناعية بموسم معروف وضوضاء ±٥٪، لـ[months] شهر. */
function syntheticBills(seed: number, months: number): BacktestEvent[] {
  const rng = seededRng(seed);
  return Array.from({ length: months }, (_, t) => ({
    t,
    value: Math.round(400 * SEASON[t % 12] * (1 + (rng() * 2 - 1) * 0.05)),
  }));
}
const households = Array.from({ length: 8 }, (_, i) => ({ id: `syn-${i}`, events: syntheticBills(100 + i, 48) }));

const flat = (history: readonly BacktestEvent[]) => ({
  predicted: history.slice(-12).reduce((s, e) => s + e.value, 0) / Math.max(1, history.slice(-12).length),
});

Deno.test("P4.5 (اصطناعي): المتنبّئ الموسمي أدق من المتوسط المسطّح على بيانات ليها موسم", () => {
  const cmp = compareBacktests(
    households,
    { version: "seasonal", predict: seasonalPredictor() },
    { version: "flat", predict: (h) => flat(h) },
    { minTrain: 14 },
  );
  assert(cmp.maeImprovement !== null && cmp.maeImprovement > 0, `improvement ${cmp.maeImprovement}`);
  assertEquals(cmp.householdsImproved, households.length);
});

Deno.test("P4.4 (اصطناعي): predictUtilityBill من غير تعريفة بيكسب المسطّح، والنطاق مترتب", () => {
  const cmp = compareBacktests(
    households,
    { version: "utility", predict: (h, t) => predictUtilityBill(h, t) },
    { version: "flat", predict: (h) => flat(h) },
    { minTrain: 14 },
  );
  assert(cmp.maeImprovement !== null && cmp.maeImprovement > 0);
  const p = predictUtilityBill(households[0].events.slice(0, 30), 30);
  assert(p.low! <= p.predicted && p.predicted <= p.high!);
});

Deno.test("P4.5: نقطة البداية من بيوت شبيهة مرفوضة تحت k=٥ حتى لو المستدعي طلب أقل (خصوصية)", () => {
  const m = SEASON as readonly number[];
  assertEquals(peerBaseline({ groupSize: MIN_PEER_GROUP - 1, multipliers: m }, 2), null);
  assert(peerBaseline({ groupSize: MIN_PEER_GROUP, multipliers: m }) !== null);
});

Deno.test("P4.7 (اصطناعي): معايرة ألفا TSB: قصير = الافتراضي، وحتمية، ومش أسوأ من الافتراضي", () => {
  assertEquals(calibratedTsbParams(new Array(MIN_CALIBRATION_DAYS - 1).fill(1)), TSB_DEFAULTS);
  const hh = generateHousehold({ id: "p", householdSize: 4, ratePerPersonPerDay: 0.5, intermittency: 0.3, days: 120, noise: 0.5 }, 5);
  const daily = hh.events.map((e) => e.value);
  const a = calibratedTsbParams(daily);
  assertEquals(a, calibratedTsbParams(daily));
  assertEquals(a.beta, TSB_DEFAULTS.beta);
  assert(a.alpha >= 0.1 && a.alpha <= 0.9);
  // لو اتغيّرت، لازم تكون MAE أقل فعلاً في نفس الـbacktest.
  const mae = (alpha: number) =>
    backtest([{ id: "x", events: hh.events }], (h) => ({ predicted: tsbRateOf(h, alpha) })).aggregate.mae!;
  assert(mae(a.alpha) <= mae(TSB_DEFAULTS.alpha));
});

import { tsbFit, tsbRate } from "./tsb.ts";
function tsbRateOf(h: readonly BacktestEvent[], alpha: number): number {
  return tsbRate(tsbFit(h.map((e) => e.value), { alpha, beta: TSB_DEFAULTS.beta }));
}

Deno.test("P4.1: كود الإنتاج مابيستوردش experiments/ (الـprobe تجربة بس)", async () => {
  const root = new URL("../../", import.meta.url).pathname;
  const hits: string[] = [];
  async function walk(dir: string) {
    for await (const e of Deno.readDir(dir)) {
      const p = `${dir}/${e.name}`;
      if (e.isDirectory) {
        if (e.name !== "node_modules") await walk(p);
      } else if (e.name.endsWith(".ts") && !p.includes("/experiments/")) {
        if (/from\s+["'][^"']*experiments\/|import\(["'][^"']*experiments\//.test(await Deno.readTextFile(p))) hits.push(p);
      }
    }
  }
  await walk(root.replace(/\/$/, ""));
  assertEquals(hits, []);
});
