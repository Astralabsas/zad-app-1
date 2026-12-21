import { CHAT_TOOLS } from "./chatTools.ts";
import { TOOLS } from "./toolDefs.ts";
import { CHILD_BLOCKED_TOOLS, MUTATING_TOOLS } from "./validators.ts";

export interface Capability {
  name: string;
  when: string;
  writes: boolean;
  childAllowed: boolean;
  where: readonly Channel[];
  /** "free": our own DB only. "external": calls an outside service (quota or money per call). */
  cost: "free" | "external";
}

// shortcut: hand-kept list of tools that call outside services; upgrade to a per-tool flag in the tool defs if it drifts.
export const EXTERNAL_TOOLS: readonly string[] = [
  "web_search", "check_price_online", "weather_forecast", "gold_price", "fetch_current_exchange_rate",
  "find_nearby_stores", "medicine_price", "compare_travel",
];

export type Channel = "app" | "telegram" | "cron";

/**
 * Returns the list of capabilities derived from CHAT_TOOLS.
 * One entry per tool, in the same order.
 */
export function capabilities(): Capability[] {
  const cron = new Set(TOOLS.map((t) => t.name));
  const chat = new Set(CHAT_TOOLS.map((t) => t.name));
  // Background-only tools (emit_insight, ask_user, ...) live only in toolDefs.ts.
  const all = [...CHAT_TOOLS, ...TOOLS.filter((t) => !chat.has(t.name))];
  return all.map((tool) => {
    const name = tool.name;
    const desc = tool.description || "";

    // Extract the first sentence: text up to and including the first of ". " / "؟" / "." at end / newline.
    const match = desc.match(/^.*?(?:\. |؟|\.$|\n)/s);
    let when = (match ? match[0] : desc).trim();

    // Max 160 chars, cut if longer.
    if (when.length > 160) {
      when = when.slice(0, 160);
    }

    // Never empty: fall back to the name.
    if (!when) {
      when = name;
    }

    return {
      name,
      when,
      writes: MUTATING_TOOLS.includes(name),
      childAllowed: !CHILD_BLOCKED_TOOLS.includes(name),
      where: [
        // One brain (plan 3.6): app and Telegram offer the same chat tools.
        ...(chat.has(name) ? ["app", "telegram"] : []),
        ...(cron.has(name) ? ["cron"] : []),
      ] as Channel[],
      cost: EXTERNAL_TOOLS.includes(name) ? "external" : "free",
    };
  });
}

/**
 * Formats a capability into a human-readable line.
 */
export function capabilityLine(c: Capability): string {
  const type = c.writes ? "كتابة" : "قراءة";
  const child = c.childAllowed ? "" : "، مش للأطفال";
  const cost = c.cost === "external" ? "، خدمة برّه" : "";
  return `${c.name}: ${c.when} [${type}${child}${cost}]`;
}

/** Keeps only the tools the registry offers on this channel. A tool missing from the registry is dropped. */
export function toolsForChannel<T extends { name: string }>(tools: T[], channel: Channel): T[] {
  const ok = new Set(capabilities().filter((c) => c.where.includes(channel)).map((c) => c.name));
  return tools.filter((t) => ok.has(t.name));
}
