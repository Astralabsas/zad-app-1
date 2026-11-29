// factCycles.ts — حقائق `restock_cycle:` المستنتجة (P3.1) ⇐ دورة شرا لكل صنف. دالة صافية، القراية في restockJudge.ts.
// P3.5: بتتحسب بس الحقيقة **المؤكدة** (source = said: العميل قالها أو رد «آه»)، حالية (مش منتهية) ومش مرفوضة («لأ»).
// المستنتجة غير المؤكدة (inferred) مش مدخل للنواقص. والفلاج ZAD_FACT_INFERENCE مقفول = خريطة فاضية = السلوك القديم بالظبط.

export interface FactCycleRow {
  key: string;
  value: string;
  confidence?: number | string | null;
  source?: string | null;
  denied_at?: string | null;
  expires_at?: string | null;
}

const PREFIX = "restock_cycle:";
const DAYS = /(\d{1,3})\s*يوم/;

/** مفتاح الصنف المطبّع ⇐ أيام الدورة (١..٣٦٥). لو الصنف ليه أكتر من حقيقة بياخد الأعلى ثقة. */
export function factCycleMap(rows: readonly FactCycleRow[], enabled = true): Map<string, number> {
  if (!enabled) return new Map();
  const best = new Map<string, { days: number; conf: number }>();
  for (const r of rows) {
    if (!r.key.startsWith(PREFIX) || r.source !== "said" || r.denied_at || r.expires_at) continue;
    const conf = Number.isFinite(Number(r.confidence)) ? Number(r.confidence) : 0;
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
