// P3.2: توصيل البحث الهجين (نص + تشابه دلالي، RRF) بترتيب ذاكرة الرسالة. مقفول افتراضياً (ZAD_HYBRID_MEMORY=1 يفتحه).
// أي فشل أو نتيجة فاضية = null، والمنادي بيرجع للترتيب القديم زي ما هو (fallback كامل).

export const HYBRID_MEMORY_FLAG = "ZAD_HYBRID_MEMORY";

export function hybridMemoryEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get(HYBRID_MEMORY_FLAG) ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

/**
 * يرتّب الملاحظات الحالية (current) بنتيجة zad_memory_hybrid_search: الهيتس الأول بترتيب الـRPC،
 * والباقي بترتيبه القديم. الملاحظات اللي مش في current بتتجاهل. null = المنادي يكمّل بالكود القديم.
 */
export async function hybridRank<T extends { id: string }>(
  sb: any,
  userId: string,
  message: string,
  queryVec: number[] | null,
  current: T[],
  limit = 12,
): Promise<T[] | null> {
  try {
    const { data, error } = await sb.rpc("zad_memory_hybrid_search", {
      p_user: userId,
      p_query_text: message,
      p_query_embedding: queryVec,
      p_limit: limit,
    });
    if (error) return null;
    if (!Array.isArray(data) || data.length === 0) return null;
    const order = new Map<string, number>();
    (data as Array<{ id: string }>).forEach((r, i) => {
      if (r && typeof r.id === "string" && !order.has(r.id)) order.set(r.id, i);
    });
    const hits = current.filter((m) => order.has(m.id))
      .sort((a, b) => (order.get(a.id) ?? 0) - (order.get(b.id) ?? 0));
    if (hits.length === 0) return null;
    const rest = current.filter((m) => !order.has(m.id));
    return [...hits, ...rest].slice(0, limit);
  } catch {
    return null;
  }
}
