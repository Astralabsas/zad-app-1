// factCycles.ts — حقائق `restock_cycle:` المستنتجة (P3.1) ⇐ دورة شرا لكل صنف. دالة صافية، القراية في restockJudge.ts.
// بتتحسب بس لو الحقيقة حالية (مش منتهية)، مش مرفوضة («لأ»)، وثقتها كفاية.

export interface FactCycleRow {
  key: string;
  value: string;
  confidence: number | string | null;
  denied_at?: string | null;
  expires_at?: string | null;
}

export const MIN_FACT_CYCLE_CONFIDENCE = 0.5;
const PREFIX = "restock_cycle:";
const DAYS = /(\d{1,3})\s*يوم/;

/** مفتاح الصنف المطبّع ⇐ أيام الدورة (١..٣٦٥). لو الصنف ليه أكتر من حقيقة بياخد الأعلى ثقة. */
export function factCycleMap(rows: readonly FactCycleRow[]): Map<string, number> {
  const best = new Map<string, { days: number; conf: number }>();
  for (const r of rows) {
    if (!r.key.startsWith(PREFIX) || r.denied_at || r.expires_at) continue;
    const conf = Number(r.confidence);
    if (!Number.isFinite(conf) || conf < MIN_FACT_CYCLE_CONFIDENCE) continue;
    const m = DAYS.exec(r.value);
    const days = m ? Number(m[1]) : NaN;
    if (!Number.isInteger(days) || days < 1 || days > 365) continue;
    const item = r.key.slice(PREFIX.length);
    if (!item) continue;
    const cur = best.get(item);
    if (!cur || conf > cur.conf) best.set(item, { days, conf });
  }
  return new Map([...best].map(([k, v]) => [k, v.days]));
}
