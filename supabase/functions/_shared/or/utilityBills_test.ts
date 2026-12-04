import {
  assert,
  assertAlmostEquals,
  assertEquals,
  assertThrows,
} from "jsr:@std/assert@1";
import { backtest, type Household, seededRng } from "./backtest.ts";
import {
  loadTariff,
  predictUtilityBill,
  tieredCharge,
  validateTiers,
} from "./utilityBills.ts";

// شرايح وهمية بالكامل لأغراض الاختبار بس، مش تعريفة حقيقية.
const FAKE_TIERS = [
  { upToUnits: 100, pricePerUnit: 1 },
  { upToUnits: 300, pricePerUnit: 2 },
  { upToUnits: null, pricePerUnit: 5 },
];
const PATTERN = [0.7, 0.7, 0.8, 0.9, 1.1, 1.4, 1.5, 1.4, 1.1, 0.9, 0.8, 0.7];

/** بيوت بفواتير شهرية موسمية (٣٦ شهر) بتذبذب صغير. */
function seasonalHouseholds(): Household[] {
  return [0, 1, 2, 3].map((i) => {
    const rng = seededRng(100 + i);
    const base = 150 + i * 40;
    return {
      id: `h${i}`,
      events: Array.from({ length: 36 }, (_, t) => ({
        t,
        value: Math.round(
          base * PATTERN[t % 12] * (1 + (rng() * 2 - 1) * 0.05) * 100,
        ) / 100,
      })),
    };
  });
}

Deno.test("tieredCharge applies marginal tiers", () => {
  assertEquals(tieredCharge(0, FAKE_TIERS), 0);
  assertEquals(tieredCharge(50, FAKE_TIERS), 50);
  assertEquals(tieredCharge(100, FAKE_TIERS), 100);
  assertEquals(tieredCharge(250, FAKE_TIERS), 100 + 150 * 2);
  assertEquals(tieredCharge(400, FAKE_TIERS), 100 + 400 + 100 * 5);
  assertEquals(tieredCharge(10, FAKE_TIERS, 7), 17);
});

Deno.test("tiers without open last tier charge excess at last price", () => {
  assertEquals(
    tieredCharge(30, [{ upToUnits: 10, pricePerUnit: 1 }, {
      upToUnits: 20,
      pricePerUnit: 3,
    }]),
    10 + 30 + 30,
  );
});

Deno.test("validateTiers and bad input", () => {
  assert(validateTiers(FAKE_TIERS));
  assert(!validateTiers([]));
  assert(
    !validateTiers([{ upToUnits: 10, pricePerUnit: 1 }, {
      upToUnits: 5,
      pricePerUnit: 2,
    }]),
  );
  assert(
    !validateTiers([{ upToUnits: null, pricePerUnit: 1 }, {
      upToUnits: 5,
      pricePerUnit: 2,
    }]),
  );
  assertThrows(() => tieredCharge(-1, FAKE_TIERS), RangeError);
  assertThrows(() => tieredCharge(5, []), RangeError);
});

Deno.test("loadTariff stub returns null without data", () => {
  assertEquals(loadTariff("XX", "electricity"), null);
  const pack = {
    country: "XX",
    utility: "water" as const,
    tiers: FAKE_TIERS,
    source: "fake",
    effectiveFrom: "2000-01-01",
  };
  assertEquals(loadTariff("XX", "water", [pack]), pack);
  assertEquals(loadTariff("XX", "gas", [pack]), null);
});

Deno.test("predictUtilityBill: seasonal units through tiers with ordered range", () => {
  const hh = seasonalHouseholds()[0];
  const hist = hh.events.slice(0, 33); // الهدف t=33 (شهر ٩)
  const p = predictUtilityBill(hist, 33, { tariff: { tiers: FAKE_TIERS } });
  const expectedUnits = 150 * PATTERN[9];
  assertAlmostEquals(p.predicted, tieredCharge(expectedUnits, FAKE_TIERS), 25);
  assert(p.low! <= p.predicted && p.predicted <= p.high!);
  assertEquals(predictUtilityBill([], 3).predicted, 0);
});

Deno.test("seasonal amount predictor (no tariff) beats flat; range covers most", () => {
  const hh = seasonalHouseholds();
  const seasonal = backtest(hh, (h, t) => predictUtilityBill(h, t), {
    minTrain: 24,
  });
  const flat = backtest(
    hh,
    (h) => ({ predicted: h.reduce((s, e) => s + e.value, 0) / h.length }),
    { minTrain: 24 },
  );
  assert(seasonal.aggregate.mae! < flat.aggregate.mae! / 2);
  assert(seasonal.aggregate.coverage! >= 0.5);
});
