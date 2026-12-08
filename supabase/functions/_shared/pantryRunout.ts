// «فاضل كام يوم» من التعريف الواحد (public.zad_pantry_runout_for، 20261231910000): نفس رقم التطبيق.
// المنادي اللي القراية عنده فشلت مايخترعش رقم: مفيش أيام، مش «خلص».

export interface RunoutRow {
  item_id: string;
  item_name: string;
  days_left: number | string | null;
  confidence: string | null;
}

export interface Runout {
  daysLeft: number;
  confidence: "known" | "approximate" | "prior" | "opened";
}

const CONFIDENCE = new Set(["known", "approximate", "prior", "opened"]);

/** الصف لو فيه رقم، وإلا null. نقي. */
export function runoutOf(row: RunoutRow | null | undefined): Runout | null {
  if (!row || row.days_left === null) return null;
  const daysLeft = Number(row.days_left);
  if (!Number.isFinite(daysLeft) || !CONFIDENCE.has(String(row.confidence))) return null;
  return { daysLeft: Math.max(0, daysLeft), confidence: row.confidence as Runout["confidence"] };
}

/** صفوف الدالة ⇒ خريطة برقم الصنف. نقي. */
export function runoutById(rows: unknown): Map<string, Runout> {
  const out = new Map<string, Runout>();
  for (const r of Array.isArray(rows) ? rows as RunoutRow[] : []) {
    const v = runoutOf(r);
    if (v) out.set(r.item_id, v);
  }
  return out;
}

/** بالاسم، لمنادي صفوفه من غير رقم صنف. اسم متكرر في البيت = الأقرب يخلص. نقي. */
export function runoutDaysByName(rows: unknown): Map<string, number> {
  const out = new Map<string, number>();
  for (const r of Array.isArray(rows) ? rows as RunoutRow[] : []) {
    const v = runoutOf(r);
    if (v) out.set(r.item_name, Math.min(v.daysLeft, out.get(r.item_name) ?? Infinity));
  }
  return out;
}

/** نطاق TSB يتقال جنب الرقم بس لو الرقم جواه؛ نطاق بيناقض daysLeft بيتشال. من غير رقم مفيش تناقض. نقي. */
export function rangeAgrees(daysLeft: number | null, low: number | null, high: number | null): boolean {
  if (daysLeft === null) return true;
  return (low === null || daysLeft >= low) && (high === null || daysLeft <= high);
}
