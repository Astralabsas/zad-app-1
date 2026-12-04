// ترتيب ذاكرة الرسالة بالكلمات. اتنقل من index.ts زي ما هو عشان flagCompare.ts يقيس نفس الكود من غير ما يشغّل السيرفر.

/**
 * استرجاع ذاكرة مرتبط بالرسالة — deterministic بدون LLM:
 * كل ملاحظة بتاخد نتيجة = (عدد الكلمات المشتركة مع الرسالة × 2) + confidence + evidence
 * + مكافأة حداثة صغيرة. الملاحظات اللي ملهاش علاقة بتفضل موجودة لكن ورا المرتبطة.
 * كلمات التوقف مستبعدة عشان «هو انا قلتلك ايه» مايرجعش كل حاجة.
 *
 * بند 31.4 — الحداثة: ملاحظة اتفكرت النهاردة أوزن من نفس الملاحظة قبل شهرين، حتى لو
 * نفس التطابق اللفظي بالظبط. تدهور خطي على 30 يوم لحد صفر — بعد شهر الحداثة مالهاش
 * أي أثر تاني، مش إنها بتبقى سالبة أو بتمسح النتيجة. last_seen اختياري (بعض القراءات
 * القديمة أو استدعاءات الاختبار ممكن ماتبعتوش) — غيابه معناه صفر مكافأة، مش استبعاد.
 */
export function rankMemoryForMessage(
  memory: Array<{ id: string; scope: string; note: string; confidence: number; evidence_count?: number; last_seen?: string | null }>,
  message: string,
  limit = 12,
): typeof memory {
  if (!memory.length) return memory;
  const STOP = new Set(["من", "في", "على", "عن", "الى", "إلى", "هذا", "هذه", "ذلك", "اللي", "الذى",
    "انا", "أنا", "انت", "أنت", "هو", "هي", "ما", "مش", "لا", "ايه", "إيه", "ازاي", "فين", "كده",
    "the", "a", "an", "is", "of", "to", "in", "and", "or"]);
  const words = message.toLowerCase()
    .replace(/[^\p{L}\p{N}\s]/gu, " ")
    .split(/\s+/)
    .filter((w) => w.length >= 3 && !STOP.has(w));
  const wordSet = new Set(words);
  const now = Date.now();
  const RECENCY_WINDOW_MS = 30 * 86400000;
  const scored = memory.map((m) => {
    const noteWords = m.note.toLowerCase().replace(/[^\p{L}\p{N}\s]/gu, " ").split(/\s+/);
    let overlap = 0;
    for (const w of noteWords) if (wordSet.has(w)) overlap++;
    const lastSeenMs = m.last_seen ? Date.parse(m.last_seen) : NaN;
    const recencyBonus = Number.isFinite(lastSeenMs)
      ? Math.max(0, 1 - (now - lastSeenMs) / RECENCY_WINDOW_MS)
      : 0;
    const score = overlap * 2 + m.confidence + Math.min(m.evidence_count ?? 0, 5) * 0.2 + recencyBonus;
    return { m, score };
  });
  return scored.sort((a, b) => b.score - a.score).slice(0, limit).map((x) => x.m);
}
