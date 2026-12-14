// oneCard.ts — row 4.6: one sentence that yields 2+ writes becomes ONE confirm card (a "bundle").
// Behind ZAD_ONE_CARD (off by default). No new write path: every line goes through the same runTool door on «تمام».

export const ONE_CARD_FLAG = "ZAD_ONE_CARD";
export const BUNDLE_TOOL = "bundle";

/** Writes that may ride in a bundle (money ones are confirm-only anyway; the rest are immediate). */
export const BUNDLEABLE_TOOLS: ReadonlySet<string> = new Set([
  "log_transaction", "add_shopping_item", "add_appointment", "add_inventory_item",
]);

export function oneCardEnabled(get: (k: string) => string | undefined): boolean {
  const v = (get(ONE_CARD_FLAG) ?? "").trim().toLowerCase();
  return v === "1" || v === "true" || v === "on";
}

/** A turn bundles only when it has 2+ bundleable calls. */
export function shouldBundle(enabled: boolean, toolNames: readonly string[]): boolean {
  return enabled && toolNames.filter((n) => BUNDLEABLE_TOOLS.has(n)).length >= 2;
}

export interface BundleLine { tool: string; input: Record<string, unknown>; summary: string }

export function bundleProposal(lines: readonly BundleLine[]) {
  return { tool: BUNDLE_TOOL, input: { items: lines }, summary: lines.map((l) => l.summary).join("، و") };
}

export interface BundleOutcome { ok: boolean; summary: string; results: Array<{ tool: string; ok: boolean; summary: string }> }

/**
 * Runs the lines the customer kept, in order. A refused or thrown line is reported by name and the
 * rest still run (and stay committed): nothing is dropped silently.
 */
export async function confirmBundle(
  rawItems: unknown,
  run: (tool: string, input: Record<string, unknown>) => Promise<string>,
): Promise<BundleOutcome> {
  const items = Array.isArray(rawItems) ? rawItems : [];
  const results: BundleOutcome["results"] = [];
  for (const it of items) {
    const tool = String((it as any)?.tool ?? "");
    const input = ((it as any)?.input ?? {}) as Record<string, unknown>;
    if (!BUNDLEABLE_TOOLS.has(tool)) { results.push({ tool, ok: false, summary: "مرفوض: أداة مش مسموحة في الكارت" }); continue; }
    try {
      const summary = await run(tool, input);
      results.push({ tool, ok: !summary.startsWith("مرفوض:"), summary });
    } catch (e) {
      results.push({ tool, ok: false, summary: `مرفوض: ${e instanceof Error ? e.message : "فشل"}` });
    }
  }
  const failed = results.filter((r) => !r.ok);
  const summary = failed.length === 0
    ? `اتسجّل ${results.length}`
    : `اتسجّل ${results.length - failed.length} من ${results.length}. ما اتسجّلش: ${failed.map((f) => f.summary).join("، ")}`;
  return { ok: results.length > 0 && failed.length === 0, summary, results };
}
