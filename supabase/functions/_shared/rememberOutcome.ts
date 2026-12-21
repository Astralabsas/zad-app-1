export type RememberOutcome = "saved" | "conflict" | "refused" | "pending";

export const CONFLICT_REPLY = "عندي ملاحظة قديمة شبهها ومختلفة. أنهي واحدة الصح؟";

/**
 * Categorizes the result string returned by the remember tool.
 * Rules:
 * - non-string or empty string ⇒ "refused"
 * - starts with "متعارضة" ⇒ "conflict"
 * - starts with "مرفوض" ⇒ "refused"
 * - contains "مستني" or "ركنتها" or "هسأل" ⇒ "pending"
 * - anything else non-empty ⇒ "saved"
 */
export function rememberOutcome(result: unknown): RememberOutcome {
  if (typeof result !== "string" || result === "") {
    return "refused";
  }

  if (result.startsWith("متعارضة")) {
    return "conflict";
  }

  if (result.startsWith("مرفوض")) {
    return "refused";
  }

  if (
    result.includes("مستني") ||
    result.includes("ركنتها") ||
    result.includes("هسأل")
  ) {
    return "pending";
  }

  return "saved";
}

/** remember مابتزوّدش ctx.mutationCount، فالحفظ الفعلي لازم يتحسب كتابة هنا وإلا الحراس بيقولوا «لسه ماعملتش» (فحص الإنتاج ٢١/١٢). */
export function rememberSaved(tool: string, result: unknown): boolean {
  // نصوص النجاح الفعلي بس من execInsightsMemory (remember)؛ «ماحفظتهاش» و«فشل الحفظ» مش حفظ.
  return tool === "remember" && typeof result === "string" && /^(اتحفظت|سجّلت الجديدة|الملاحظة موجودة)/.test(result);
}
