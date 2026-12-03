// staples.ts — E33-1: سمة «صنف أساسي في البيت» (zad_household_twin). بقواعد مش بموديل، من أيام الشرا الفعلية
// (zad_inventory_observations) بنفس تطبيع الأسامي ونفس «العادة» اللي في restockCycle.ts. الصنف أساسي لما:
//   • اتشرى في STAPLE_MIN_DAYS أيام مختلفة على الأقل، ودورته (الوسيط) STAPLE_MAX_CYCLE يوم أو أقل،
//   • و٢ من كل ٣ مسافات على الأقل قريبة من الدورة (±٥٠٪).
// دليل أقل = مفيش سمة. الثقة = انتظام المسافات × كفاية الدليل (٥ أيام = كاملة). الضعف مع الوقت في SQL (zad_twin_weight).

import { habitCycleDays, priorCycleDays, restockKey } from "../_shared/restockCycle.ts";

const DAY_MS = 86_400_000;

export const STAPLE_MIN_DAYS = 3;
export const STAPLE_MAX_CYCLE = 90;
export const STAPLE_REGULAR_SHARE = 2 / 3;
/** نفس نافذة قراية الملاحظات في index.ts. */
export const STAPLE_WINDOW_DAYS = 240;

export interface StaplePantryRow {
  item_name: string | null;
  restock_mode?: string | null;
  restock_cycle_days?: number | null;
}

export interface StapleTrait {
  trait: "staple";
  key: string;
  value: { item: string; cycle_days: number; first_bought: string; last_bought: string; set_by_customer: boolean };
  evidence_count: number;
  window_days: number;
  confidence: number;
}

export function stapleTraits(
  observations: ReadonlyArray<{ item_name: string | null; observed_at: string | null }>,
  pantry: readonly StaplePantryRow[],
  now = Date.now(),
): StapleTrait[] {
  const by = new Map<string, { name: string; latest: number; days: Set<string> }>();
  for (const o of observations) {
    const name = String(o.item_name ?? "").trim();
    const key = restockKey(name);
    const at = Date.parse(String(o.observed_at ?? ""));
    if (!key || !Number.isFinite(at) || at > now || now - at > STAPLE_WINDOW_DAYS * DAY_MS) continue;
    const e = by.get(key) ?? { name, latest: at, days: new Set<string>() };
    if (at >= e.latest) [e.name, e.latest] = [name, at];
    e.days.add(new Date(at).toISOString().slice(0, 10));
    by.set(key, e);
  }

  const out: StapleTrait[] = [];
  for (const [key, e] of by) {
    const days = [...e.days].sort();
    if (days.length < STAPLE_MIN_DAYS || priorCycleDays(e.name) === null) continue;
    const rows = pantry.filter((p) => restockKey(String(p.item_name ?? "")) === key);
    if (rows.some((p) => p.restock_mode === "occasional")) continue;
    const learned = habitCycleDays(days);
    if (learned === null || learned > STAPLE_MAX_CYCLE) continue;
    const gaps = days.slice(1).map((d, i) => (Date.parse(d) - Date.parse(days[i])) / DAY_MS);
    const regular = gaps.filter((g) => g >= learned * 0.5 && g <= learned * 1.5).length / gaps.length;
    if (regular < STAPLE_REGULAR_SHARE) continue;
    const override = Number(rows.find((p) => p.restock_cycle_days != null)?.restock_cycle_days);
    const byCustomer = Number.isInteger(override) && override >= 1 && override <= 365;
    out.push({
      trait: "staple",
      key,
      value: {
        item: e.name.slice(0, 80),
        cycle_days: byCustomer ? override : learned,
        first_bought: days[0],
        last_bought: days[days.length - 1],
        set_by_customer: byCustomer,
      },
      evidence_count: days.length,
      window_days: STAPLE_WINDOW_DAYS,
      confidence: Math.round(regular * Math.min(1, (days.length - 1) / 4) * 100) / 100,
    });
  }
  return out.sort((a, b) => b.confidence - a.confidence || b.evidence_count - a.evidence_count).slice(0, 40);
}
