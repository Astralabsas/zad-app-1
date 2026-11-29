import { assert, assertAlmostEquals, assertEquals } from "jsr:@std/assert@1";
import {
  backtest,
  compareBacktests,
  type Household,
  type Predictor,
  seededRng,
} from "./backtest.ts";
import {
  learnMultipliers,
  MIN_PEER_GROUP,
  monthOfYear,
  peerBaseline,
  resolveMultipliers,
  seasonalPredictor,
} from "./seasonMultipliers.ts";

const SUMMER_PEAK = [
  0.7,
  0.7,
  0.8,
  0.9,
  1.1,
  1.4,
  1.5,
  1.4,
  1.1,
  0.9,
  0.8,
  0.7,
];

function seasonalHouseholds(): Household[] {
  return [0, 1, 2, 3].map((i) => {
    const rng = seededRng(200 + i);
    const base = 150 + i * 40;
    return {
      id: `h${i}`,
      events: Array.from({ length: 36 }, (_, t) => ({
        t,
        value: Math.round(
          base * SUMMER_PEAK[t % 12] * (1 + (rng() * 2 - 1) * 0.05) * 100,
        ) / 100,
      })),
    };
  });
}

Deno.test("monthOfYear wraps and handles offset", () => {
  assertEquals(monthOfYear(13), 1);
  assertEquals(monthOfYear(0, 5), 5);
  assertEquals(monthOfYear(-1), 11);
});

Deno.test("peerBaseline requires group size >= 5", () => {
  assertEquals(
    peerBaseline({ groupSize: MIN_PEER_GROUP - 1, multipliers: SUMMER_PEAK }),
    null,
  );
  assertEquals(
    peerBaseline({ groupSize: 4, multipliers: SUMMER_PEAK }, 1),
    null,
  ); // k مابينزلش عن ٥
  const ok = peerBaseline({ groupSize: 5, multipliers: SUMMER_PEAK })!;
  assertAlmostEquals(ok.reduce((s, x) => s + x, 0) / 12, 1, 1e-9);
  assertEquals(peerBaseline(null), null);
  assertEquals(peerBaseline({ groupSize: 9, multipliers: [1, 2] }), null);
});

Deno.test("learnMultipliers needs seasonal signal and recovers the pattern", () => {
  assertEquals(learnMultipliers([]), null);
  assertEquals(
    learnMultipliers([{ t: 0, value: 5 }, { t: 12, value: 6 }]),
    null,
  ); // شهر واحد بس
  const events = Array.from(
    { length: 36 },
    (_, t) => ({ t, value: 100 * SUMMER_PEAK[t % 12] }),
  );
  const m = learnMultipliers(events)!;
  assert(m[6] > m[0] * 1.6);
  assertAlmostEquals(m.reduce((s, x) => s + x, 0) / 12, 1, 1e-9);
});

Deno.test("resolveMultipliers falls back to peers on thin history", () => {
  const peers = { groupSize: 12, multipliers: SUMMER_PEAK };
  const r = resolveMultipliers([{ t: 0, value: 10 }], peers)!;
  assertEquals(r.source, "peers");
  assertEquals(
    resolveMultipliers([{ t: 0, value: 10 }], {
      groupSize: 3,
      multipliers: SUMMER_PEAK,
    }),
    null,
  );
});

Deno.test("seasonal predictor beats flat baseline in backtest", () => {
  const hh = seasonalHouseholds();
  const flat: Predictor = (h) => ({
    predicted: h.reduce((s, e) => s + e.value, 0) / Math.max(1, h.length),
  });
  const cmp = compareBacktests(
    hh,
    { version: "seasonal", predict: seasonalPredictor() },
    { version: "flat", predict: flat },
    { minTrain: 24 },
  );
  assert(cmp.maeImprovement! > 0);
  assertEquals(cmp.householdsImproved, hh.length);
});

Deno.test("peer cold-start helps a new household early", () => {
  const hh: Household[] = seasonalHouseholds().map((h) => ({
    id: h.id,
    events: h.events.slice(0, 18),
  }));
  const flat: Predictor = (h) => ({
    predicted: h.reduce((s, e) => s + e.value, 0) / Math.max(1, h.length),
  });
  const withPeers = backtest(
    hh,
    seasonalPredictor({ peers: { groupSize: 20, multipliers: SUMMER_PEAK } }),
    { minTrain: 3 },
  );
  const base = backtest(hh, flat, { minTrain: 3 });
  assert(withPeers.aggregate.mae! < base.aggregate.mae!);
});
