/**
 * م٤.٤ فواتير الكهربا والمية والغاز بالموسم: خط أساس موسمي من تاريخ الشهور + محرك شرايح الأسعار.
 * دوال صافية: من غير شبكة ولا قاعدة بيانات.
 *
 * مهم: أسعار الشرايح بتتبعت كبيانات من حزمة البلد (من مصدرها الرسمي). ممنوع أي رقم تعريفة حقيقي في الكود.
 * الزمن `t` رقم شهر تصاعدي، والشهر في السنة = (t + startMonth) mod 12 (زي seasonMultipliers.ts).
 */

import type { BacktestEvent, Prediction } from "./backtest.ts";
import {
  monthOfYear,
  type PeerGroupStats,
  resolveMultipliers,
} from "./seasonMultipliers.ts";

export type UtilityKind = "electricity" | "water" | "gas";

/** شريحة: سعر الوحدة لحد `upToUnits` (تراكمي). الشريحة الأخيرة `upToUnits: null` = بلا سقف. */
export interface TariffTier {
  upToUnits: number | null;
  pricePerUnit: number;
}

/** تعريفة جاية من حزمة البلد. الأسعار مالهاش مصدر هنا غير البيانات نفسها. */
export interface TariffSchedule {
  country: string;
  utility: UtilityKind;
  /** رسوم ثابتة شهرية (اختياري). */
  fixedMonthlyFee?: number;
  tiers: readonly TariffTier[];
  /** مصدر الأسعار (رابط أو اسم جهة) وتاريخ سريانها، للعرض والتدقيق. */
  source: string;
  effectiveFrom: string;
}

/**
 * مكان تحميل التعريفة من حزمة البلد. ده stub: لسه مافيش مخزن بيانات، فبيرجّع null.
 * لما البيانات تتوصّل بيتملا من مصدرها الرسمي، ماتتكتبش بإيدينا هنا.
 */
export function loadTariff(
  _country: string,
  _utility: UtilityKind,
  packs?: readonly TariffSchedule[],
): TariffSchedule | null {
  if (!packs) return null;
  return packs.find((p) => p.country === _country && p.utility === _utility) ??
    null;
}

export function validateTiers(tiers: readonly TariffTier[]): boolean {
  if (tiers.length === 0) return false;
  let prev = 0;
  for (let i = 0; i < tiers.length; i++) {
    const t = tiers[i];
    if (!Number.isFinite(t.pricePerUnit) || t.pricePerUnit < 0) return false;
    const last = i === tiers.length - 1;
    if (t.upToUnits === null) {
      if (!last) return false;
    } else if (!Number.isFinite(t.upToUnits) || t.upToUnits <= prev) {
      return false;
    } else prev = t.upToUnits;
  }
  return true;
}

/** فاتورة شرايح هامشية: كل وحدة بسعر الشريحة اللي واقعة فيها. وحدات فوق آخر سقف بتتحاسب بآخر سعر. */
export function tieredCharge(
  units: number,
  tiers: readonly TariffTier[],
  fixedFee = 0,
): number {
  if (!Number.isFinite(units) || units < 0) {
    throw new RangeError("units must be >= 0");
  }
  if (!validateTiers(tiers)) throw new RangeError("invalid tiers");
  let remaining = units;
  let lower = 0;
  let total = 0;
  for (const t of tiers) {
    if (remaining <= 0) break;
    const cap = t.upToUnits === null ? Infinity : t.upToUnits - lower;
    const used = Math.min(remaining, cap);
    total += used * t.pricePerUnit;
    remaining -= used;
    if (t.upToUnits !== null) lower = t.upToUnits;
  }
  if (remaining > 0) total += remaining * tiers[tiers.length - 1].pricePerUnit;
  return total + fixedFee;
}

export interface UtilityBillOptions {
  startMonth?: number;
  /** إحصاءات مجمّعة من بيوت شبيهة (k>=5) لنقطة البداية. */
  peers?: PeerGroupStats | null;
  /** التعريفة. من غيرها التاريخ والتوقع بيتحسبوا كمبالغ مباشرة. */
  tariff?: Pick<TariffSchedule, "tiers" | "fixedMonthlyFee"> | null;
  /** معامل عرض النطاق على انحراف الباقي (١.٢٨ ≈ ٨٠٪). */
  z?: number;
}

const DEFAULT_Z = 1.28;
/** عرض نطاق افتراضي (نسبي) لما التاريخ قليل. */
const THIN_HISTORY_SPREAD = 0.3;

/**
 * توقع فاتورة شهر `t`. التاريخ `history` استهلاك (وحدات) لو في tariff، أو مبالغ لو مفيش.
 * الخط الأساسي: مستوى آخر ١٢ شهر بعد إزالة الموسم × مضاعف الشهر. النطاق من انحراف الباقي النسبي،
 * وبيتحوّل عبر التعريفة (الفاتورة تصاعدية مع الوحدات فالنطاق بيفضل مترتب).
 */
export function predictUtilityBill(
  history: readonly BacktestEvent[],
  t: number,
  opts?: UtilityBillOptions,
): Prediction {
  const start = opts?.startMonth ?? 0;
  const z = opts?.z ?? DEFAULT_Z;
  const toAmount = (units: number): number => {
    const u = Math.max(0, units);
    return opts?.tariff
      ? tieredCharge(u, opts.tariff.tiers, opts.tariff.fixedMonthlyFee ?? 0)
      : u;
  };
  if (history.length === 0) return { predicted: 0 };
  const r = resolveMultipliers(history, opts?.peers, { startMonth: start });
  const mult = r?.multipliers ?? new Array<number>(12).fill(1);
  const recent = history.slice(-12);
  const deseason = recent.map((e) => e.value / mult[monthOfYear(e.t, start)]);
  const level = deseason.reduce((s, x) => s + x, 0) / deseason.length;
  const units = level * mult[monthOfYear(t, start)];
  // الانحراف النسبي حوالين المستوى (لو مفيش موسم متعلَّم بيتحسب على الخام).
  let spread = THIN_HISTORY_SPREAD;
  if (recent.length >= 4 && level > 0) {
    const varr = deseason.reduce((s, x) => s + (x - level) ** 2, 0) /
      (deseason.length - 1);
    spread = Math.sqrt(varr) / level;
  }
  const lowUnits = units * Math.max(0, 1 - z * spread);
  const highUnits = units * (1 + z * spread);
  return {
    predicted: toAmount(units),
    low: toAmount(lowUnits),
    high: toAmount(highUnits),
  };
}
