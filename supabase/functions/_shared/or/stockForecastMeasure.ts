/**
 * E15: قياس دقة توقع المخزن («قرب يخلص / لسه موجود / خلص») على بيانات مُحاكاة واقعية، قبل ما حد يفتح فلاج.
 * حساب بس (مابيقراش ولا بيكتب). كل بيت بيتولّد بـseed ثابت، فالأرقام نفسها في كل تشغيل.
 *
 * الطرق المقاسة:
 *  - tsb: pantryForecast من قرايات المستوى (الافتراضي، والمتعاير = ZAD_CALIBRATED_TSB).
 *  - cycle: restockCycle (الدورة − الأيام من آخر شرا).
 *  - dose: medicineRunOut (الرصيد ÷ جرعات اليوم × وحدات الجرعة). للدوا بس.
 * المقياس: MAPE على «الأيام الباقية الفعلية» (فعلية ≥ 1 يوم)، ومعاه الوسيط، وتغطية (كام مرة قدر يتوقع أصلاً)،
 * ودقة وتغطية حالة «قرب يخلص» (الفعلي ≤ ٣ أيام، نفس WARN_DAYS).
 * القيود: بيانات مُحاكاة مش من بيوت حقيقية؛ الرقم ده سقف تفاؤل مش دليل على الحي.
 */
import { restockVerdict, priorCycleDays, cycleDays } from "../restockCycle.ts";
import { pantryForecast, type LevelReading } from "./pantryForecast.ts";
import { medicineRunOut } from "./medicineRunOut.ts";

const DAY_MS = 86_400_000;
const T0 = Date.UTC(2026, 0, 1);
const HORIZON = 150;
const WARM_UP = 21;
export const SOON_DAYS = 3;

export type Kind = "food" | "drink" | "medicine";
export type Method = "tsb" | "tsb_calibrated" | "cycle" | "dose";

export interface ItemSpec {
  name: string;
  kind: Kind;
  /** وحدات في العبوة. */
  pack: number;
  /** متوسط الاستهلاك في اليوم (وحدات). */
  daily: number;
  /** احتمال إن اليوم فيه استهلاك أصلاً (1 = كل يوم؛ أقل = متقطع). */
  pDay: number;
  /** تذبذب كمية اليوم (معامل اختلاف). */
  cv: number;
  /** مضاعف الجمعة والسبت. */
  weekend: number;
  /** احتمال إن الفرد يسجّل قراية في اليوم. */
  logProb: number;
  /** دوا: جرعات في اليوم المكتوبة، وبيتعرف بيها الحساب بالجرعة. null = عند الطلب (PRN). */
  scheduledDoses?: number | null;
  /** دوا: نسبة الجرعات اللي بتتاخد فعلاً. */
  adherence?: number;
  /** ضروري ولا شهوة (الحقيقة اللي بنقيس عليها التصنيف). */
  essential: boolean;
}

export const FIXTURES: readonly ItemSpec[] = [
  { name: "عيش", kind: "food", pack: 10, daily: 4, pDay: 1, cv: 0.25, weekend: 1.2, logProb: 0.35, essential: true },
  { name: "لبن", kind: "food", pack: 4, daily: 1, pDay: 0.9, cv: 0.4, weekend: 1.3, logProb: 0.35, essential: true },
  { name: "بيض", kind: "food", pack: 30, daily: 3, pDay: 0.7, cv: 0.5, weekend: 1.4, logProb: 0.3, essential: true },
  { name: "فراخ", kind: "food", pack: 6, daily: 0.8, pDay: 0.6, cv: 0.5, weekend: 1.5, logProb: 0.3, essential: true },
  { name: "رز", kind: "food", pack: 10, daily: 0.5, pDay: 0.8, cv: 0.4, weekend: 1.2, logProb: 0.25, essential: true },
  { name: "سكر", kind: "food", pack: 10, daily: 0.3, pDay: 0.9, cv: 0.4, weekend: 1, logProb: 0.2, essential: true },
  { name: "شوكولاتة", kind: "food", pack: 12, daily: 0.4, pDay: 0.3, cv: 0.9, weekend: 1.8, logProb: 0.2, essential: false },
  { name: "مياه", kind: "drink", pack: 12, daily: 3, pDay: 1, cv: 0.3, weekend: 1.2, logProb: 0.3, essential: true },
  { name: "شاي", kind: "drink", pack: 20, daily: 1, pDay: 0.95, cv: 0.3, weekend: 1.1, logProb: 0.25, essential: true },
  { name: "عصير", kind: "drink", pack: 6, daily: 0.6, pDay: 0.4, cv: 0.8, weekend: 1.7, logProb: 0.25, essential: false },
  // دوا: مزمن مرتين في اليوم، ضغط مرة، مسكن عند الطلب. (الكورس بمدة محددة بيتقاس بالتست: الرصيد ÷ الجرعات = أيام الكورس بالظبط.)
  { name: "دوا سكر", kind: "medicine", pack: 60, daily: 2, pDay: 1, cv: 0, weekend: 1, logProb: 0.9, scheduledDoses: 2, adherence: 0.93, essential: true },
  { name: "دوا ضغط", kind: "medicine", pack: 30, daily: 1, pDay: 1, cv: 0, weekend: 1, logProb: 0.9, scheduledDoses: 1, adherence: 0.88, essential: true },
  { name: "مسكن", kind: "medicine", pack: 20, daily: 1, pDay: 0.15, cv: 0.3, weekend: 1.3, logProb: 0.9, scheduledDoses: null, adherence: 1, essential: false },
];

/** مولّد عشوائي ثابت (mulberry32). */
function rng(seed: number) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

interface Trace {
  demand: number[];
  /** المستوى آخر كل يوم (بعد الاستهلاك والشرا). */
  level: number[];
  readings: LevelReading[];
  readingDay: boolean[];
  purchaseDays: string[];
  purchaseIdx: number[];
}

const iso = (d: number, h = 12) => new Date(T0 + d * DAY_MS + h * 3_600_000).toISOString();

export function simulate(spec: ItemSpec, seed: number): Trace {
  const r = rng(seed * 7919 + spec.name.length * 131 + spec.pack);
  const demand: number[] = [];
  for (let d = 0; d < HORIZON; d++) {
    const dow = new Date(T0 + d * DAY_MS).getUTCDay();
    const wk = dow === 5 || dow === 6 ? spec.weekend : 1;
    let x = 0;
    if (spec.scheduledDoses) {
      for (let k = 0; k < spec.scheduledDoses; k++) if (r() < (spec.adherence ?? 1)) x += 1;
    } else if (r() < spec.pDay) {
      x = Math.max(0, (spec.daily / spec.pDay) * wk * (1 + spec.cv * (r() * 2 - 1)));
    }
    demand.push(x);
  }
  const level: number[] = [];
  const readings: LevelReading[] = [];
  const readingDay: boolean[] = [];
  const purchaseDays: string[] = [];
  const purchaseIdx: number[] = [];
  let lvl = spec.pack;
  let pendingBuy = -1;
  purchaseDays.push(iso(0, 9));
  purchaseIdx.push(0);
  readings.push({ qty: lvl, at: iso(0, 9) });
  for (let d = 0; d < HORIZON; d++) {
    lvl = Math.max(0, lvl - demand[d]);
    if (pendingBuy === d) {
      lvl += spec.pack;
      purchaseDays.push(iso(d, 17));
      purchaseIdx.push(d);
      readings.push({ qty: lvl, at: iso(d, 17) });
      pendingBuy = -1;
    }
    // الشرا بيتقرر لما المستوى يقل عن يوم استهلاك، بتأخير ٠–٢ يوم.
    if (pendingBuy < 0 && lvl <= Math.max(spec.daily, 1)) {
      pendingBuy = d + Math.floor(r() * 3);
      if (pendingBuy === d) { lvl += spec.pack; purchaseDays.push(iso(d, 17)); purchaseIdx.push(d); readings.push({ qty: lvl, at: iso(d, 17) }); pendingBuy = -1; }
    }
    level.push(lvl);
    const logged = r() < spec.logProb;
    readingDay.push(logged);
    if (logged) readings.push({ qty: lvl, at: iso(d, 20) });
  }
  return { demand, level, readings, readingDay, purchaseDays, purchaseIdx };
}

/** الأيام الفعلية لحد ما المستوى [lvl] (آخر يوم d) يخلص، بالاستهلاك اللي حصل بعد كده. null لو ماخلصش في الأفق. */
export function actualDaysLeft(demand: readonly number[], d: number, lvl: number): number | null {
  let left = lvl;
  for (let k = d + 1; k < demand.length; k++) {
    if (demand[k] >= left && demand[k] > 0) return (k - d - 1) + left / demand[k];
    left -= demand[k];
  }
  return null;
}

export interface Checkpoint {
  predicted: number | null;
  actual: number;
}

function medicineToday(d: number) {
  return new Date(T0 + d * DAY_MS).toISOString().slice(0, 10);
}

export function checkpoints(spec: ItemSpec, seed: number, method: Method): Checkpoint[] {
  const tr = simulate(spec, seed);
  const out: Checkpoint[] = [];
  for (let d = WARM_UP; d < HORIZON - 30; d++) {
    if (!tr.readingDay[d]) continue;
    const lvl = tr.level[d];
    if (lvl <= 0) continue;
    const actual = actualDaysLeft(tr.demand, d, lvl);
    if (actual === null || actual < 1) continue;
    const now = T0 + d * DAY_MS + 21 * 3_600_000;
    const readings = tr.readings.filter((x) => Date.parse(x.at) <= now);
    let predicted: number | null = null;
    if (method === "tsb" || method === "tsb_calibrated") {
      predicted = pantryForecast(lvl, readings, 0, now, method === "tsb_calibrated").daysLeft;
    } else if (method === "cycle") {
      const days = tr.purchaseDays.filter((p) => Date.parse(p) <= now);
      const cyc = cycleDays(priorCycleDays(spec.name), days);
      const last = days.reduce((m, p) => Math.max(m, Date.parse(p)), 0);
      predicted = cyc === null ? null : Math.max(0, cyc - (now - last) / DAY_MS);
    } else {
      const ru = medicineRunOut({ remaining_quantity: lvl, daily_dose_count: spec.scheduledDoses ?? null, units_per_dose: 1 }, medicineToday(d));
      predicted = ru ? ru.remaining / ru.dailyUnits : null;
    }
    out.push({ predicted, actual });
  }
  return out;
}

export interface Score {
  n: number;
  /** نسبة النقط اللي اتوقّعت أصلاً. */
  coverage: number;
  mape: number | null;
  medianApe: number | null;
  /** «قرب يخلص» (الفعلي ≤ ٣ أيام): كام اتنبّه عليه قبل ما يخلص. */
  soonRecall: number | null;
  soonPrecision: number | null;
}

const round3 = (x: number) => Math.round(x * 1000) / 1000;

export function score(points: readonly Checkpoint[]): Score {
  const predicted = points.filter((p) => p.predicted !== null);
  const apes = predicted.map((p) => Math.abs((p.predicted as number) - p.actual) / p.actual).sort((a, b) => a - b);
  const mean = apes.length ? apes.reduce((s, x) => s + x, 0) / apes.length : null;
  const actualSoon = points.filter((p) => p.actual <= SOON_DAYS);
  const flagged = predicted.filter((p) => (p.predicted as number) <= SOON_DAYS);
  const hit = flagged.filter((p) => p.actual <= SOON_DAYS).length;
  const recalled = actualSoon.filter((p) => p.predicted !== null && (p.predicted as number) <= SOON_DAYS).length;
  return {
    n: points.length,
    coverage: points.length ? round3(predicted.length / points.length) : 0,
    mape: mean === null ? null : round3(mean),
    medianApe: apes.length ? round3(apes[Math.floor(apes.length / 2)]) : null,
    soonRecall: actualSoon.length ? round3(recalled / actualSoon.length) : null,
    soonPrecision: flagged.length ? round3(hit / flagged.length) : null,
  };
}

export const SEEDS = [1, 2, 3, 4, 5];

export function measure(kinds: readonly Kind[], method: Method): Score {
  const all: Checkpoint[] = [];
  for (const spec of FIXTURES) {
    if (!kinds.includes(spec.kind)) continue;
    for (const s of SEEDS) all.push(...checkpoints(spec, s, method));
  }
  return score(all);
}

/** أحسن/أسوأ صنف بالاسم (للتفصيل في الدوك). */
export function measureByItem(method: Method): Array<{ name: string; kind: Kind } & Score> {
  return FIXTURES.map((spec) => ({
    name: spec.name,
    kind: spec.kind,
    ...score(SEEDS.flatMap((s) => checkpoints(spec, s, method))),
  }));
}

/** دقة تصنيف «ضروري/شهوة» (isEssential بتاع restockCycle) على تاريخ الشرا المُحاكى بعد [WARM_UP*3] يوم. */
export function essentialAccuracy(): { n: number; correct: number; accuracy: number; falseEssential: number; missedEssential: number } {
  let n = 0, correct = 0, falseEssential = 0, missedEssential = 0;
  for (const spec of FIXTURES) {
    if (spec.kind === "medicine") continue;
    for (const s of SEEDS) {
      const tr = simulate(spec, s);
      const days = tr.purchaseDays.map((p) => p.slice(0, 10));
      const cyc = cycleDays(priorCycleDays(spec.name), days);
      const v = restockVerdict({ name: spec.name, quantity: 1, purchaseDays: tr.purchaseDays }, T0 + HORIZON * DAY_MS);
      n++;
      if (v.essential === spec.essential) correct++;
      else if (v.essential) falseEssential++;
      else missedEssential++;
      void cyc;
    }
  }
  return { n, correct, accuracy: round3(correct / n), falseEssential, missedEssential };
}
