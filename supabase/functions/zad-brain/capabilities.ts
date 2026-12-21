import { CHAT_TOOLS } from "./chatTools.ts";
import { CHILD_BLOCKED_TOOLS, MUTATING_TOOLS } from "./validators.ts";

export interface Capability {
  name: string;
  when: string;
  writes: boolean;
  childAllowed: boolean;
  where: readonly ("app" | "telegram")[];
}

/**
 * Returns the list of capabilities derived from CHAT_TOOLS.
 * One entry per tool, in the same order.
 */
export function capabilities(): Capability[] {
  return CHAT_TOOLS.map((tool) => {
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
      // Telegram runs the same zad-brain
      where: ["app", "telegram"] as const,
    };
  });
}

/**
 * Formats a capability into a human-readable line.
 */
export function capabilityLine(c: Capability): string {
  const type = c.writes ? "كتابة" : "قراءة";
  const child = c.childAllowed ? "" : "، مش للأطفال";
  return `${c.name}: ${c.when} [${type}${child}]`;
}
