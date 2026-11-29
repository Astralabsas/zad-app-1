import { assert, assertEquals } from "jsr:@std/assert@1";
import { compareBacktests, seededRng } from "./backtest.ts";
import {
  intervalAccuracy,
  intervalEvents,
  intervalsDays,
  lastIntervalPredictor,
  meanIntervalPredictor,
  medianIntervalPredictor,
  PROMISE_MAX_MAPE,
  purchasePromise,
  purchaseTimes,
} from "./purchaseIntervals.ts";

const DAY = 86_400_000;
const NOW = Date.parse("2026-11-29T12:00:00Z");
const ago = (d: number) => new Date(NOW - d * DAY).toISOString();

Deno.test("purchaseTimes: same-day receipt + bank = one purchase; future and junk dropped", () => {
  const sameTrip = new Date(NOW - 10 * DAY + 3_600_000).toISOString();
  const t = purchaseTimes([ago(10), sameTrip, ago(3), "bad", ago(-2)], NOW);
  assertEquals(t.length, 2);
  assertEquals(Math.round(intervalsDays(t)[0]), 7);
});

Deno.test("promise: steady 7-day habit, next purchase in 6 days -> not within 48h", () => {
  const p = purchasePromise({ purchases: [ago(36), ago(29), ago(22), ago(15), ago(8), ago(1)], onList: false }, NOW);
  assert(p);
  assertEquals(p.intervalDays, 7);
  assertEquals(p.within48h, false);
});

Deno.test("promise: steady 7-day habit, due in a day -> within 48h and carries the list signal", () => {
  const p = purchasePromise({ purchases: [ago(41), ago(34), ago(27), ago(20), ago(13), ago(6)], onList: true }, NOW);
  assert(p);
  assertEquals(p.within48h, true);
  assertEquals(p.onList, true);
});

Deno.test("promise: overdue habit stays within 48h", () => {
  const p = purchasePromise({ purchases: [ago(50), ago(43), ago(36), ago(29), ago(22), ago(15)], onList: false }, NOW);
  assert(p);
  assertEquals(p.within48h, true);
});

Deno.test("promise: too little history -> no promise", () => {
  assertEquals(purchasePromise({ purchases: [ago(20), ago(10), ago(1)], onList: false }, NOW), null);
  assertEquals(purchasePromise({ purchases: [], onList: true }, NOW), null);
});

Deno.test("promise: erratic item (measured error above the bar) -> no promise", () => {
  const purchases = [ago(60), ago(55), ago(35), ago(33), ago(10), ago(2)];
  assertEquals(purchasePromise({ purchases, onList: false }, NOW), null);
  const acc = intervalAccuracy(intervalsDays(purchaseTimes(purchases, NOW)));
  assert(acc.mape! > PROMISE_MAX_MAPE, `mape ${acc.mape}`);
});

Deno.test("backtest: median beats last-interval and mean on habitual items with one-off outliers", () => {
  const rng = seededRng(42);
  const households = Array.from({ length: 30 }, (_, i) => {
    const base = 5 + (i % 6) * 3;
    const days = Array.from({ length: 12 }, (_, k) => {
      const noise = (rng() - 0.5) * 0.2 * base;
      const outlier = k % 5 === 4 ? base * 2.2 : 0; // ضيوف أو سفر
      return Math.max(1, base + noise + outlier);
    });
    return { id: `h${i}`, events: intervalEvents(days) };
  });
  const opts = { minTrain: 2 };
  const median = { version: "median", predict: medianIntervalPredictor };
  const vsLast = compareBacktests(households, median, { version: "last", predict: lastIntervalPredictor }, opts);
  const vsMean = compareBacktests(households, median, { version: "mean", predict: meanIntervalPredictor }, opts);
  assert(vsLast.candidate.aggregate.mape! < vsLast.baseline.aggregate.mape!, `${vsLast.candidate.aggregate.mape} vs last ${vsLast.baseline.aggregate.mape}`);
  assert(vsMean.candidate.aggregate.mape! < vsMean.baseline.aggregate.mape!, `${vsMean.candidate.aggregate.mape} vs mean ${vsMean.baseline.aggregate.mape}`);
});
