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
