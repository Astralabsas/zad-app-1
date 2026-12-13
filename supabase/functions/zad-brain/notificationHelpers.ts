export function normalizeClientClassification(raw: unknown): "completed" | "failed_or_pending" | "informational" | "ambiguous" {
  const value = String(raw ?? "").toLowerCase();
  if (value === "completed_transaction") return "completed";
  if (value === "failed_or_pending_transaction") return "failed_or_pending";
  if (value === "informational_only") return "informational";
  return "ambiguous";
}

export async function sha256Hex(text: string): Promise<string> {
  const bytes = new TextEncoder().encode(text);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** R11: وقت نشر الإشعار من الجهاز (ms)، مقبول من ٣٠ يوم فاتوا لحد يوم قدام؛ غير كده null. */
export function validPostedAt(raw: unknown, now = Date.now()): number | null {
  if (typeof raw !== "number" || !Number.isFinite(raw)) return null;
  return raw >= now - 30 * 86_400_000 && raw <= now + 86_400_000 ? Math.trunc(raw) : null;
}

export const SECOND_TRANSACTION_GAP_MS = 10 * 60_000;

/** R11: نفس النص بوقتين معروفين بينهم أكتر من ١٠ دقايق = معاملة تانية حقيقية. وقت ناقص = تكرار. */
export function isSecondTransaction(existingMs: number | null, newMs: number | null): boolean {
  return existingMs !== null && newMs !== null && Math.abs(existingMs - newMs) > SECOND_TRANSACTION_GAP_MS;
}
