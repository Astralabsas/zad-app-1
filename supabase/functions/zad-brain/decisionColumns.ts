// 4.1: أعمدة سجل القرار الاختيارية على zad_insights؛ مابنكتبش حاجة غير القيم الصالحة.
const strs = (v: unknown): string[] | undefined => {
  const a = Array.isArray(v) ? v.map((x) => String(x).trim().slice(0, 120)).filter(Boolean).slice(0, 5) : [];
  return a.length ? a : undefined;
};

export function decisionColumns(input: { reasons?: unknown; confidence?: unknown; alternatives?: unknown }) {
  const c = typeof input.confidence === "number" && input.confidence >= 0 && input.confidence <= 1 ? input.confidence : undefined;
  const out: { reasons?: string[]; confidence?: number; alternatives?: string[] } = {};
  const r = strs(input.reasons), a = strs(input.alternatives);
  if (r) out.reasons = r;
  if (c !== undefined) out.confidence = c;
  if (a) out.alternatives = a;
  return out;
}
